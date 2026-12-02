import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! La série à faire, comme la barre basse du téléphone la propose : où on en
//! est (« A1 · Série 3 »), l'exercice, puis ce qu'il faut faire (« 8 reps ×
//! 82,5 kg »). Les textes arrivent déjà formatés du téléphone : la montre ne
//! connaît ni les unités ni les règles d'affichage, et n'a pas à les tenir à
//! jour en double.
class TargetView extends WatchUi.View {

    private var _waiting as String = "";
    private var _done as String = "";
    private var _sending as String = "";
    private var _lost as String = "";

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _waiting = WatchUi.loadResource(Rez.Strings.Waiting) as String;
        _done = WatchUi.loadResource(Rez.Strings.Done) as String;
        _sending = WatchUi.loadResource(Rez.Strings.Sending) as String;
        _lost = WatchUi.loadResource(Rez.Strings.Lost) as String;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var app = getApp();
        var width = dc.getWidth();
        var height = dc.getHeight();
        var target = app.target;

        if (target == null) {
            paragraph(dc, app.done ? _done : _waiting, Graphics.FONT_SMALL, height / 2, 3);
            return;
        }

        var set = target["set"];
        if (set instanceof String) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 22 / 100, Graphics.FONT_XTINY, set, CENTERED);
        }

        var name = target["name"];
        if (name instanceof String) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            paragraph(dc, name, Graphics.FONT_MEDIUM, height * 40 / 100, 2);
        }

        var detail = target["detail"];
        if (detail instanceof String) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 62 / 100, Graphics.FONT_LARGE, detail, CENTERED);
        }

        if (app.status == STATUS_SENDING) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 82 / 100, Graphics.FONT_XTINY, _sending, CENTERED);
        } else if (app.status == STATUS_LOST) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(width / 2, height * 82 / 100, Graphics.FONT_XTINY, _lost, CENTERED);
        }
    }

    //! Un texte qui peut être long (« Développé couché incliné haltères »),
    //! replié sur `lines` lignes au plus dans la largeur utile d'un écran
    //! rond, tronqué au-delà. La demi-ligne en plus couvre l'interligne :
    //! sans elle, deux lignes pleines ne tiennent pas et le texte est coupé
    //! dès la première.
    private function paragraph(dc as Dc, text as String, font as Graphics.FontType, y as Number, lines as Number) as Void {
        var width = dc.getWidth();
        var fontHeight = dc.getFontHeight(font);
        var fitted = Graphics.fitTextToArea(text, font, width * 80 / 100, fontHeight * lines + fontHeight / 2, true);
        dc.drawText(width / 2, y, font, fitted, CENTERED);
    }
}

const CENTERED = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
