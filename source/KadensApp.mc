import Toybox.Application;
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
//! Messages reçus du téléphone :
//!   { "t" => "target", "key", "name", "set", "detail" }  la série à faire
//!   { "t" => "done" }                                    plus rien à cocher
//!   { "t" => "ack", "seq" }                              validation reçue
//!
//! Messages envoyés :
//!   { "t" => "hello" }                    au lancement : « renvoie la cible »
//!   { "t" => "validate", "key", "seq" }   bouton haut
class KadensApp extends Application.AppBase {

    //! Sans accusé passé ce délai, la validation est déclarée non transmise.
    //! La montre ne la rejoue pas : la série se coche alors sur le téléphone.
    private const ACK_TIMEOUT_MS = 3000;

    //! La cible annoncée, telle que reçue. `null` tant que rien n'est arrivé.
    var target as Dictionary? = null;
    //! Le téléphone a annoncé qu'il ne restait rien à cocher.
    var done as Boolean = false;
    //! Où en est la dernière validation : STATUS_IDLE, STATUS_SENDING ou STATUS_LOST.
    var status as Number = STATUS_IDLE;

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
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new TargetView(), new TargetDelegate() ];
    }

    //! Un message du téléphone. Tout ce qui n'est pas compris est ignoré :
    //! une version plus récente de l'app mobile ne doit pas faire planter la
    //! montre.
    function onPhoneMessage(msg as Communications.PhoneAppMessage) as Void {
        var data = msg.data;
        System.println("[kadens] reçu du téléphone : " + data);
        if (!(data instanceof Dictionary)) {
            return;
        }

        var type = data["t"];
        if (!(type instanceof String)) {
            return;
        }

        if (type.equals("target")) {
            target = data;
            done = false;
        } else if (type.equals("done")) {
            target = null;
            done = true;
        } else if (type.equals("ack")) {
            var seq = data["seq"];
            if (_pendingSeq != null && seq instanceof Number && seq == _pendingSeq) {
                settle(STATUS_IDLE);
            }
        } else {
            return;
        }

        WatchUi.requestUpdate();
    }

    //! Le bouton haut. Ne coche rien ici : demande au téléphone de le faire,
    //! pour la cible affichée et pour elle seule (le téléphone vérifie `key`).
    function validate() as Void {
        var current = target;
        var timer = _ackTimer;
        if (current == null || _pendingSeq != null || timer == null) {
            return;
        }

        var key = current["key"];
        if (!(key instanceof String)) {
            return;
        }

        _seq += 1;
        _pendingSeq = _seq;
        status = STATUS_SENDING;

        Communications.transmit(
            { "t" => "validate", "key" => key, "seq" => _seq },
            null,
            new TransmitListener(_seq)
        );
        timer.start(method(:onAckTimeout), ACK_TIMEOUT_MS, false);

        WatchUi.requestUpdate();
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
