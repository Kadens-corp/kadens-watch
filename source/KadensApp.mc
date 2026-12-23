import Toybox.Application;
import Toybox.Attention;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! La télécommande de l'écran de séance de Kadens Mobile.
//!
//! La montre ne sait rien de la séance. Le téléphone lui annonce la série
//! courante (`target`), elle l'affiche, et un appui sur le bouton haut lui
//! renvoie `validate`. C'est le téléphone qui coche, avec le même chemin que
//! son propre bouton : ici il n'y a ni journal, ni file, ni logique métier.
//!
//! Seule chose qui lui appartient : l'activité Garmin (`Recording`), qu'elle
//! enregistre pendant la séance.
//!
//! Messages reçus du téléphone :
//!   { "t" => "session", "title", "sets" }                séance en cours, séries cochées
//!   { "t" => "target", "key", "name", "set", "detail" }  la série à faire
//!   { "t" => "done" }                                    plus rien à cocher
//!   { "t" => "ack", "seq" }                              validation reçue
//!   { "t" => "rest", "left", "total" }                   repos, en ms ; `left` à 0 : plus de repos
//!
//! Messages envoyés :
//!   { "t" => "hello" }                    au lancement : « renvoie la cible »
//!   { "t" => "validate", "key", "seq", ["reps"] }   bouton haut
//!   { "t" => "reps", "key", "reps" }      reps corrigées avant de valider
class KadensApp extends Application.AppBase {

    //! Sans accusé passé ce délai, la validation est déclarée non transmise.
    //! La montre ne la rejoue pas : la série se coche alors sur le téléphone.
    private const ACK_TIMEOUT_MS = 3000;
    //! Le temps d'enchaîner les « + » avant d'écrire au téléphone.
    private const REPS_SETTLE_MS = 600;
    //! La borne de la feuille de saisie du téléphone.
    private const REPS_MAX = 200;
    //! Le plus court délai qu'accepte un `Timer`.
    private const TIMER_MIN_MS = 50;

    //! La cible annoncée, telle que reçue. `null` tant que rien n'est arrivé.
    var target as Dictionary? = null;
    //! Le téléphone a annoncé qu'il ne restait rien à cocher.
    var done as Boolean = false;
    //! La page affichée : PAGE_SET, PAGE_REPS ou PAGE_HEART.
    var page as Number = PAGE_SET;
    //! Les reps réglées ici et pas encore reprises par le téléphone. `null` le
    //! reste du temps : la valeur est alors celle de la cible.
    var editedReps as Number? = null;
    private var _repsTimer as Timer.Timer? = null;

    //! Où en est la dernière validation : STATUS_IDLE, STATUS_SENDING ou STATUS_LOST.
    var status as Number = STATUS_IDLE;

    //! Durée totale du repos en cours, en ms. Sert l'anneau, pas le calcul.
    var restTotal as Number = 0;
    //! L'échéance du repos, sur le chronomètre de la montre (`System.getTimer`).
    //! Le téléphone envoie une durée : les deux horloges n'ont pas à s'accorder.
    private var _restEndsAt as Number? = null;
    //! Le tic-tac de l'écran : fin du repos, durée et cœur de l'activité. Un seul
    //! minuteur pour les deux, une appli n'en a que trois et ils servent tous.
    private var _clock as Timer.Timer? = null;

    //! L'activité Garmin de la séance.
    var recording as Recording = new Recording();
    //! Ce qu'elle est devenue une fois close : OUTCOME_NONE tant qu'elle court.
    var outcome as Number = OUTCOME_NONE;

    //! Numéro de la dernière validation envoyée. Repart de zéro à chaque
    //! lancement : le `hello` envoyé au démarrage dit au téléphone d'oublier
    //! les numéros qu'il a déjà vus.
    private var _seq as Number = 0;
    //! La validation qui attend son accusé. Une seule à la fois : un second
    //! appui pendant l'attente est ignoré, c'est ce qui empêche le double appui
    //! de cocher deux séries.
    private var _pendingSeq as Number? = null;
    private var _ackTimer as Timer.Timer? = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        _ackTimer = new Timer.Timer();
        _clock = new Timer.Timer();
        _repsTimer = new Timer.Timer();
        Communications.registerForPhoneAppMessages(method(:onPhoneMessage));
        // Le téléphone a pu annoncer la cible avant le lancement de l'appli :
        // on la redemande plutôt que d'attendre la prochaine série cochée.
        Communications.transmit({ "t" => "hello" }, null, new TransmitListener(0));
    }

    function onStop(state as Dictionary?) as Void {
        var timer = _ackTimer;
        if (timer != null) {
            timer.stop();
        }
        var clock = _clock;
        if (clock != null) {
            clock.stop();
        }
        stopRepsTimer();
        // Appli fermée sans passer par le menu (batterie, geste système) : une
        // séance enregistrée en trop se supprime, une séance perdue non.
        if (recording.isOpen()) {
            recording.finish(true);
        }
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new TargetView(), new TargetDelegate() ];
    }

    //! Un message du téléphone. Tout ce qui n'est pas compris est ignoré :
    //! une version plus récente de l'app mobile ne doit pas faire planter la
    //! montre.
    function onPhoneMessage(msg as Communications.PhoneAppMessage) as Void {
        var data = msg.data;
        if (!(data instanceof Dictionary)) {
            return;
        }

        var type = data["t"];
        if (!(type instanceof String)) {
            return;
        }

        if (type.equals("session")) {
            var title = data["title"];
            var sets = data["sets"];
            if (outcome == OUTCOME_NONE && title instanceof String && sets instanceof Number) {
                recording.start(title, sets);
                recording.progress(sets);
                scheduleClock();
            }
        } else if (type.equals("target")) {
            keepOrDropEdit(data);
            target = data;
            done = false;
        } else if (type.equals("done")) {
            target = null;
            done = true;
            dropEdit();
            page = PAGE_SET;
            clearRest();
        } else if (type.equals("ack")) {
            var seq = data["seq"];
            if (_pendingSeq != null && seq instanceof Number && seq == _pendingSeq) {
                settle(STATUS_IDLE);
            }
        } else if (type.equals("rest")) {
            var left = data["left"];
            var total = data["total"];
            if (left instanceof Number && total instanceof Number) {
                startRest(left, total);
            }
        } else {
            return;
        }

        WatchUi.requestUpdate();
    }

    //! Ce qu'il reste du repos, en ms. Zéro quand il n'y en a pas.
    //!
    //! La soustraction reste juste quand `getTimer` repasse par zéro (tous les
    //! 50 jours) : les deux nombres débordent de la même façon.
    function restLeft() as Number {
        var endsAt = _restEndsAt;
        if (endsAt == null) {
            return 0;
        }
        var left = endsAt - System.getTimer();
        return left > 0 ? left : 0;
    }

    //! Démarre, ajuste ou efface le repos. Séance finie, il n'y a plus de série
    //! à attendre : on garde « Séance terminée » plutôt qu'un décompte.
    private function startRest(left as Number, total as Number) as Void {
        clearRest();
        if (left <= 0 || done) {
            return;
        }
        restTotal = total;
        _restEndsAt = System.getTimer() + left;
        scheduleClock();
    }

    private function clearRest() as Void {
        _restEndsAt = null;
        restTotal = 0;
    }

    //! Arme le prochain tic. Pendant un repos, il vise le changement de seconde
    //! plutôt qu'un pas fixe : le décompte ne dérive pas et la vibration tombe à
    //! l'échéance. Sans repos ni activité, l'écran ne bouge pas : pas de tic.
    private function scheduleClock() as Void {
        var clock = _clock;
        if (clock == null) {
            return;
        }
        clock.stop();

        var delay = 1000;
        if (_restEndsAt != null) {
            var left = restLeft();
            delay = left % 1000;
            if (delay < TIMER_MIN_MS) {
                delay = left < TIMER_MIN_MS ? TIMER_MIN_MS : delay + 1000;
            }
        } else if (!recording.isOpen()) {
            return;
        }
        clock.start(method(:onClock), delay, false);
    }

    function onClock() as Void {
        if (_restEndsAt != null && restLeft() == 0) {
            clearRest();
            alertRestOver();
        }
        scheduleClock();
        WatchUi.requestUpdate();
    }

    //! Le choix du menu de fin : garder l'activité ou la supprimer.
    function endRecording(save as Boolean) as Void {
        if (!recording.finish(save)) {
            outcome = OUTCOME_FAILED;
        } else {
            outcome = save ? OUTCOME_SAVED : OUTCOME_DISCARDED;
        }
        clearRest();
        scheduleClock();
        WatchUi.requestUpdate();
    }

    //! Fin du repos : deux impulsions, et l'écran s'allume. Le réglage de
    //! vibration de la montre reste maître.
    private function alertRestOver() as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([
                new Attention.VibeProfile(100, 400),
                new Attention.VibeProfile(0, 200),
                new Attention.VibeProfile(100, 400)
            ] as Array<Attention.VibeProfile>);
        }
        if (Attention has :backlight) {
            try {
                Attention.backlight(true);
            } catch (e) {
                // Un AMOLED refuse de rester allumé trop longtemps : la
                // vibration a déjà averti.
            }
        }
    }

    //! Le bouton haut. Ne coche rien ici : demande au téléphone de le faire,
    //! pour la cible affichée et pour elle seule (le téléphone vérifie `key`).
    function validate() as Void {
        var current = target;
        var timer = _ackTimer;
        if (current == null || _pendingSeq != null || timer == null || outcome != OUTCOME_NONE) {
            return;
        }

        var key = current["key"];
        if (!(key instanceof String)) {
            return;
        }

        _seq += 1;
        _pendingSeq = _seq;
        status = STATUS_SENDING;

        // Les reps qu'on voit partent avec la validation : si le réglage n'est
        // pas encore arrivé, la série est quand même consignée comme affichée.
        var reps = editedReps;
        var message = reps == null
            ? { "t" => "validate", "key" => key, "seq" => _seq }
            : { "t" => "validate", "key" => key, "seq" => _seq, "reps" => reps };
        stopRepsTimer();
        Communications.transmit(message, null, new TransmitListener(_seq));
        timer.start(method(:onAckTimeout), ACK_TIMEOUT_MS, false);

        WatchUi.requestUpdate();
    }

    //! Page suivante ou précédente, en boucle. La page des reps se saute quand
    //! la série n'en a pas (un cardio, une durée).
    function movePage(step as Number) as Void {
        if (target == null || outcome != OUTCOME_NONE) {
            return;
        }
        page = (page + step + PAGE_COUNT) % PAGE_COUNT;
        if (page == PAGE_REPS && shownReps() == null) {
            page = (page + step + PAGE_COUNT) % PAGE_COUNT;
        }
        WatchUi.requestUpdate();
    }

    //! Les reps de la série à venir. 0 : inconnues, à saisir. `null` : la série ne
    //! se compte pas en reps, ou le téléphone est trop ancien pour les régler.
    function shownReps() as Number? {
        var edited = editedReps;
        if (edited != null) {
            return edited;
        }
        var current = target;
        var reps = current == null ? null : current["reps"];
        return reps instanceof Number ? reps : null;
    }

    //! Une rep de plus ou de moins. Affichée tout de suite, envoyée une fois les
    //! appuis finis.
    function adjustReps(step as Number) as Void {
        var reps = shownReps();
        var timer = _repsTimer;
        if (reps == null || timer == null || _pendingSeq != null || outcome != OUTCOME_NONE) {
            return;
        }
        var next = reps + step;
        if (next < 1 || next > REPS_MAX) {
            return;
        }
        editedReps = next;
        timer.stop();
        timer.start(method(:onRepsSettled), REPS_SETTLE_MS, false);
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(50, 40)] as Array<Attention.VibeProfile>);
        }
        WatchUi.requestUpdate();
    }

    function onRepsSettled() as Void {
        var current = target;
        var reps = editedReps;
        var key = current == null ? null : current["key"];
        if (reps == null || !(key instanceof String)) {
            return;
        }
        Communications.transmit({ "t" => "reps", "key" => key, "reps" => reps }, null, new TransmitListener(0));
    }

    //! Une cible arrive. Le réglage tient tant qu'elle porte la même série et que
    //! le téléphone ne l'a pas repris ; sur une autre série, il n'a plus de sens.
    private function keepOrDropEdit(next as Dictionary) as Void {
        var current = target;
        var key = current == null ? null : current["key"];
        var nextKey = next["key"];
        var same = key instanceof String && nextKey instanceof String && key.equals(nextKey);
        if (!same && page == PAGE_REPS) {
            page = PAGE_SET;
        }
        var edited = editedReps;
        var reps = next["reps"];
        if (!same || (edited != null && reps instanceof Number && reps == edited)) {
            dropEdit();
        }
    }

    private function dropEdit() as Void {
        editedReps = null;
        stopRepsTimer();
    }

    private function stopRepsTimer() as Void {
        var timer = _repsTimer;
        if (timer != null) {
            timer.stop();
        }
    }

    function onAckTimeout() as Void {
        settle(STATUS_LOST);
        WatchUi.requestUpdate();
    }

    //! L'envoi de la validation `seq` a échoué avant même d'atteindre le
    //! téléphone. Inutile d'attendre la fin du délai pour le dire.
    function transmitFailed(seq as Number) as Void {
        if (_pendingSeq != null && seq == _pendingSeq) {
            settle(STATUS_LOST);
            WatchUi.requestUpdate();
        }
    }

    private function settle(next as Number) as Void {
        var timer = _ackTimer;
        if (timer != null) {
            timer.stop();
        }
        _pendingSeq = null;
        status = next;
    }
}

enum {
    STATUS_IDLE,
    STATUS_SENDING,
    STATUS_LOST
}

enum {
    PAGE_SET,
    PAGE_REPS,
    PAGE_HEART,
    PAGE_COUNT
}

enum {
    OUTCOME_NONE,
    OUTCOME_SAVED,
    OUTCOME_DISCARDED,
    OUTCOME_FAILED
}

//! Le sort d'un envoi vers le téléphone. `onComplete` dit seulement que le
//! message est parti, pas qu'il a été traité : c'est l'accusé (`ack`) qui
//! fait foi.
class TransmitListener extends Communications.ConnectionListener {

    private var _seq as Number;

    //! `seq` à zéro pour un message qui n'attend pas d'accusé (`hello`).
    function initialize(seq as Number) {
        ConnectionListener.initialize();
        _seq = seq;
    }

    function onComplete() as Void {
    }

    function onError() as Void {
        if (_seq != 0) {
            getApp().transmitFailed(_seq);
        }
    }
}

function getApp() as KadensApp {
    return Application.getApp() as KadensApp;
}
