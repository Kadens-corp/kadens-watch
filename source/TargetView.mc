import Toybox.Graphics;
import Toybox.Lang;
import Toybox.UserProfile;
import Toybox.WatchUi;

//! L'appli pendant une séance : trois pages qu'on fait défiler (glissement
//! vertical, ou HAUT et BAS sur la Forerunner).
//!
//!   PAGE_SET    la série à faire, ou le repos quand il court
//!   PAGE_REPS   les reps de la série à venir, à corriger avant de valider
//!   PAGE_HEART  la fréquence cardiaque et sa zone
//!
//! Les textes de la série arrivent déjà formatés du téléphone : la montre ne
//! connaît ni les unités ni les règles d'affichage, et n'a pas à les tenir à
//! jour en double.
class TargetView extends WatchUi.View {

    private var _logo as WatchUi.BitmapResource? = null;
    //! Les seuils des zones cardiaques du profil : minimum de la zone 1, puis le
    //! maximum de chacune des cinq.
    private var _zones as Array<Number> = [] as Array<Number>;

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _logo = WatchUi.loadResource(Rez.Drawables.Logo) as WatchUi.BitmapResource;
        _zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);

        var app = getApp();
        var target = app.target;

        if (app.outcome != OUTCOME_NONE) {
            message(dc, app.outcome == OUTCOME_SAVED ? Rez.Strings.Saved
                : app.outcome == OUTCOME_DISCARDED ? Rez.Strings.Discarded : Rez.Strings.Failed);
            return;
        }

        if (target == null) {
            if (app.done) {
                text(dc, 16, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, app.recording.summary());
                message(dc, Rez.Strings.Done);
                if (app.recording.isOpen()) {
                    paragraph(dc, WatchUi.loadResource(Rez.Strings.SaveHint) as String,
                        74, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, 2);
                }
            } else {
                waiting(dc);
            }
            return;
        }

        if (app.page == PAGE_REPS) {
            repsPage(dc, app, target);
        } else if (app.page == PAGE_HEART) {
            heartPage(dc, app, target);
        } else if (app.restLeft() > 0) {
            restPage(dc, app, target);
        } else {
            setPage(dc, app, target);
        }

        dots(dc, app.page);
        footer(dc, app.status);
    }

    // --- Les pages -----------------------------------------------------------

    private function waiting(dc as Dc) as Void {
        var logo = _logo;
        if (logo != null) {
            dc.drawBitmap((dc.getWidth() - logo.getWidth()) / 2,
                dc.getHeight() * 32 / 100 - logo.getHeight() / 2, logo);
        }
        paragraph(dc, WatchUi.loadResource(Rez.Strings.Waiting) as String,
            64, Graphics.FONT_SMALL, Graphics.COLOR_WHITE, 2);
    }

    //! La série à faire, comme la barre basse du téléphone la propose.
    private function setPage(dc as Dc, app as KadensApp, target as Dictionary) as Void {
        text(dc, 16, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, app.recording.summary());
        text(dc, 26, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, field(target, "set"));

        // Sans valeurs à annoncer (série libre), le nom prend le centre.
        var detail = detailOf(app, target);
        paragraph(dc, field(target, "name"), detail.equals("") ? 52 : 44,
            Graphics.FONT_MEDIUM, Graphics.COLOR_WHITE, 2);
        text(dc, 66, Graphics.FONT_LARGE, Graphics.COLOR_WHITE, detail);
    }

    //! Le repos : le décompte en grand, un anneau qui se vide, et dessous la
    //! série qui vient. Le bouton haut la valide toujours, comme la barre basse
    //! du téléphone : c'est elle qu'il faut avoir sous les yeux.
    private function restPage(dc as Dc, app as KadensApp, target as Dictionary) as Void {
        ring(dc, app.restLeft(), app.restTotal);
        text(dc, 16, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, app.recording.summary());
        text(dc, 40, Graphics.FONT_NUMBER_HOT, Graphics.COLOR_WHITE, clock(app.restLeft()));
        paragraph(dc, field(target, "name"), 64, Graphics.FONT_SMALL, Graphics.COLOR_WHITE, 1);
        paragraph(dc, join(field(target, "set"), detailOf(app, target)), 77,
            Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, 1);
    }

    //! Les reps de la série à venir, avec un « - » et un « + » à toucher. Seule
    //! page où l'écran répond au doigt : il y règle un nombre, il n'y valide rien.
    private function repsPage(dc as Dc, app as KadensApp, target as Dictionary) as Void {
        var width = dc.getWidth();
        var y = dc.getHeight() / 2;
        var reps = app.shownReps();

        text(dc, 18, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, field(target, "set"));
        paragraph(dc, field(target, "name"), 29, Graphics.FONT_TINY, Graphics.COLOR_WHITE, 1);
        text(dc, 50, Graphics.FONT_NUMBER_HOT, Graphics.COLOR_WHITE,
            reps == null || reps == 0 ? "--" : reps.format("%d"));
        text(dc, 69, Graphics.FONT_TINY, Graphics.COLOR_LT_GRAY,
            WatchUi.loadResource(Rez.Strings.Reps) as String);
        if (app.restLeft() > 0) {
            text(dc, 79, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, clock(app.restLeft()));
        }

        var radius = width * 9 / 100;
        var arm = radius / 2;
        var left = width * 20 / 100;
        var right = width - left;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(left, y, radius);
        dc.fillCircle(right, y, radius);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(5);
        dc.drawLine(left - arm, y, left + arm, y);
        dc.drawLine(right - arm, y, right + arm, y);
        dc.drawLine(right, y - arm, right, y + arm);
        dc.setPenWidth(1);
    }

    //! Le cœur en grand, sa zone sur un cadran, et ce qu'on attend.
    private function heartPage(dc as Dc, app as KadensApp, target as Dictionary) as Void {
        var heart = app.recording.heart();
        var zone = heart == null ? 0 : zoneOf(heart);

        gauge(dc, zone);
        text(dc, 18, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, app.recording.duration());
        text(dc, 40, Graphics.FONT_NUMBER_HOT, Graphics.COLOR_WHITE,
            heart == null ? "--" : heart.format("%d"));

        text(dc, 58, Graphics.FONT_TINY, zone == 0 ? Graphics.COLOR_LT_GRAY : ZONE_COLORS[zone - 1],
            zone == 0 ? "bpm" : "bpm · Z" + zone.format("%d"));

        text(dc, 69, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY, app.recording.averages());
        text(dc, 79, Graphics.FONT_XTINY, Graphics.COLOR_WHITE,
            app.restLeft() > 0
                ? (WatchUi.loadResource(Rez.Strings.Rest) as String) + " " + clock(app.restLeft())
                : field(target, "set"));
    }

    // --- Les pièces ----------------------------------------------------------

    //! La zone cardiaque de 1 à 5, ou 0 sous la zone 1 et sans profil.
    private function zoneOf(heart as Number) as Number {
        if (_zones.size() < 6 || heart < _zones[0]) {
            return 0;
        }
        for (var i = 1; i < 5; i++) {
            if (heart <= _zones[i]) {
                return i;
            }
        }
        return 5;
    }

    //! Cinq secteurs sur 240 degrés, ouverts vers le bas ; celui de la zone
    //! courante s'allume.
    private function gauge(dc as Dc, zone as Number) as Void {
        var center = dc.getWidth() / 2;
        for (var i = 0; i < 5; i++) {
            var on = i + 1 == zone;
            var start = (570 - 48 * i - 1) % 360;
            var end = (570 - 48 * (i + 1) + 1) % 360;
            dc.setPenWidth(on ? 14 : 6);
            dc.setColor(on ? ZONE_COLORS[i] : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(center, center, center - 8, Graphics.ARC_CLOCKWISE, start, end);
        }
        dc.setPenWidth(1);
    }

    //! La part de repos qui reste, le long du bord, dans le sens des aiguilles.
    private function ring(dc as Dc, left as Number, total as Number) as Void {
        if (total <= 0) {
            return;
        }
        var center = dc.getWidth() / 2;
        var radius = center - 6;
        dc.setPenWidth(8);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(center, center, radius);

        // En dixièmes : 360 fois une heure en millisecondes frôlerait la limite
        // d'un entier.
        var sweep = 360 * (left / 100) / (total / 100);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (sweep >= 360) {
            dc.drawCircle(center, center, radius);
        } else if (sweep > 0) {
            dc.drawArc(center, center, radius, Graphics.ARC_CLOCKWISE, 90, (450 - sweep) % 360);
        }
        dc.setPenWidth(1);
    }

    //! Où on en est des trois pages, sur le bord gauche.
    private function dots(dc as Dc, page as Number) as Void {
        var x = dc.getWidth() * 6 / 100;
        var y = dc.getHeight() / 2;
        for (var i = 0; i < PAGE_COUNT; i++) {
            var on = i == page;
            dc.setColor(on ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y + (i - 1) * 16, on ? 5 : 4);
        }
    }

    //! Le sort de la dernière validation, au bas de l'écran.
    private function footer(dc as Dc, status as Number) as Void {
        if (status == STATUS_SENDING) {
            text(dc, 89, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY,
                WatchUi.loadResource(Rez.Strings.Sending) as String);
        } else if (status == STATUS_LOST) {
            text(dc, 89, Graphics.FONT_XTINY, Graphics.COLOR_RED,
                WatchUi.loadResource(Rez.Strings.Lost) as String);
        }
    }

    //! Ce qu'il faut faire. Tant que le téléphone n'a pas repris les reps réglées
    //! ici, son texte dit encore l'ancienne valeur : on montre la nouvelle.
    private function detailOf(app as KadensApp, target as Dictionary) as String {
        var edited = app.editedReps;
        return edited == null ? field(target, "detail") : edited.format("%d") + " reps";
    }

    private function field(target as Dictionary, name as String) as String {
        var value = target[name];
        return value instanceof String ? value : "";
    }

    private function join(a as String, b as String) as String {
        return a.equals("") ? b : b.equals("") ? a : a + " · " + b;
    }

    //! Arrondi au-dessus, comme le téléphone : zéro veut dire fini.
    private function clock(ms as Number) as String {
        var seconds = (ms + 999) / 1000;
        return (seconds / 60).format("%d") + ":" + (seconds % 60).format("%02d");
    }

    private function message(dc as Dc, id as ResourceId) as Void {
        paragraph(dc, WatchUi.loadResource(id) as String, 50, Graphics.FONT_SMALL, Graphics.COLOR_WHITE, 3);
    }

    //! Une ligne centrée, à `percent` pour cent de la hauteur.
    private function text(dc as Dc, percent as Number, font as Graphics.FontType, color as Graphics.ColorType, value as String) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * percent / 100, font, value, CENTERED);
    }

    //! Un texte qui peut être long (« Développé couché incliné haltères »),
    //! replié sur `lines` lignes au plus dans la largeur utile d'un écran
    //! rond, tronqué au-delà. La demi-ligne en plus couvre l'interligne :
    //! sans elle, deux lignes pleines ne tiennent pas et le texte est coupé
    //! dès la première.
    private function paragraph(dc as Dc, value as String, percent as Number, font as Graphics.FontType, color as Graphics.ColorType, lines as Number) as Void {
        var lineHeight = dc.getFontHeight(font);
        var fitted = Graphics.fitTextToArea(value, font, dc.getWidth() * 78 / 100, lineHeight * lines + lineHeight / 2, true);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() * percent / 100, font, fitted == null ? "" : fitted, CENTERED);
    }
}

const CENTERED = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

//! De la zone 1 à la zone 5, les teintes que Garmin utilise sur ses cadrans.
const ZONE_COLORS = [
    Graphics.COLOR_LT_GRAY, Graphics.COLOR_BLUE, Graphics.COLOR_GREEN,
    Graphics.COLOR_ORANGE, Graphics.COLOR_RED
] as Array<Graphics.ColorValue>;
