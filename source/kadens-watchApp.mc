import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class kadens_watchApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    // onStart() is called on application start up
    function onStart(state as Dictionary?) as Void {
    }

    // onStop() is called when your application is exiting
    function onStop(state as Dictionary?) as Void {
    }

    // Return the initial view of your application here
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new kadens_watchView(), new kadens_watchDelegate() ];
    }

}

function getApp() as kadens_watchApp {
    return Application.getApp() as kadens_watchApp;
}