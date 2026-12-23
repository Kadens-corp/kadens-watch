import Toybox.Lang;
import Toybox.WatchUi;

//! Ce qu'on fait de l'activité quand on quitte : reprendre, enregistrer ou
//! supprimer. `saveFirst` place le choix sur « Enregistrer », pour une séance
//! dont tout est coché.
function pushEndMenu(saveFirst as Boolean) as Void {
    var menu = new WatchUi.Menu2({ :title => Rez.Strings.EndTitle });
    menu.addItem(new WatchUi.MenuItem(Rez.Strings.Resume, null, :resume, null));
    menu.addItem(new WatchUi.MenuItem(Rez.Strings.Save, null, :save, null));
    menu.addItem(new WatchUi.MenuItem(Rez.Strings.Discard, null, :discard, null));
    if (saveFirst) {
        menu.setFocus(1);
    }
    WatchUi.pushView(menu, new EndMenuDelegate(), WatchUi.SLIDE_UP);
}

class EndMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :discard) {
            // Supprimer ne se rattrape pas : une seconde question, posée sur « Non ».
            var sure = new WatchUi.Menu2({ :title => Rez.Strings.DiscardTitle });
            sure.addItem(new WatchUi.MenuItem(Rez.Strings.No, null, :resume, null));
            sure.addItem(new WatchUi.MenuItem(Rez.Strings.Yes, null, :discardSure, null));
            WatchUi.switchToView(sure, new EndMenuDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        if (id == :save) {
            getApp().endRecording(true);
        } else if (id == :discardSure) {
            getApp().endRecording(false);
        }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
