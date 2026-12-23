import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.Sensor;

//! L'activité Garmin enregistrée pendant la séance, à la place de l'activité
//! « Musculation » de la montre : durée, fréquence cardiaque, calories, et un
//! tour par série cochée. Garmin Connect la reçoit à la synchro et la passe à
//! Strava si les deux comptes sont liés.
//!
//! Elle ne revient pas dans Kadens : l'import ne crée jamais de séance pour un
//! renfo enregistré à la montre (`kadens/docs/feature-activity-import.md`).
class Recording {

    private var _session as ActivityRecording.Session? = null;
    //! Le plus grand nombre de séries cochées déjà vu. Décocher puis recocher
    //! une série n'ajoute pas un second tour.
    private var _sets as Number = 0;

    function initialize() {
    }

    //! Une activité est-elle ouverte, donc à enregistrer ou à supprimer ?
    function isOpen() as Boolean {
        return _session != null;
    }

    //! Démarre l'activité. Sans effet si elle court déjà. Un refus de la montre
    //! ne bloque rien : l'appli reste une télécommande.
    function start(title as String, sets as Number) as Void {
        if (_session != null) {
            return;
        }
        try {
            Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
            var session = ActivityRecording.createSession({
                :name => title,
                :sport => Activity.SPORT_TRAINING,
                :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
            });
            if (session.start()) {
                _session = session;
                _sets = sets;
            }
        } catch (e) {
            _session = null;
        }
    }

    //! Le téléphone annonce combien de séries sont cochées : une de plus, un tour.
    function progress(sets as Number) as Void {
        var session = _session;
        if (session != null && sets > _sets) {
            session.addLap();
            _sets = sets;
        }
    }

    //! Clôt l'activité. Rend `false` si la montre a refusé : elle reste alors
    //! ouverte, pour pouvoir réessayer.
    function finish(save as Boolean) as Boolean {
        var session = _session;
        if (session == null) {
            return false;
        }
        if (session.isRecording()) {
            session.stop();
        }
        var ok = save ? session.save() : session.discard();
        if (ok) {
            _session = null;
            Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
        }
        return ok;
    }

    //! « 42:07 », ou « 1:02:07 » au-delà d'une heure.
    function duration() as String {
        var info = Activity.getActivityInfo();
        if (_session == null || info == null) {
            return "";
        }
        var time = info.timerTime;
        var seconds = time == null ? 0 : time / 1000;
        var text = (seconds / 60 % 60).format(seconds >= 3600 ? "%02d" : "%d")
            + ":" + (seconds % 60).format("%02d");
        if (seconds >= 3600) {
            text = (seconds / 3600).format("%d") + ":" + text;
        }
        return text;
    }

    //! La fréquence cardiaque du moment, ou `null` tant que la montre la cherche.
    function heart() as Number? {
        return Activity.getActivityInfo().currentHeartRate;
    }

    //! « moy. 121 · 210 kcal », avec ce que la montre sait.
    function averages() as String {
        var info = Activity.getActivityInfo();
        var text = "";
        var average = info.averageHeartRate;
        if (average != null) {
            text = "moy. " + average.format("%d");
        }
        var calories = info.calories;
        if (calories != null) {
            text += (text.equals("") ? "" : " · ") + calories.format("%d") + " kcal";
        }
        return text;
    }

    //! « 42:07 · 128 bpm ». Sans mesure du cœur, la durée seule.
    function summary() as String {
        var beat = heart();
        var text = duration();
        if (beat == null || text.equals("")) {
            return text;
        }
        return text + " · " + beat.format("%d") + " bpm";
    }
}
