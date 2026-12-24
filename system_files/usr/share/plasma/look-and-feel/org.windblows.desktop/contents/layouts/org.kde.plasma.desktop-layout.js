// WindBlows default desktop.
//
// One taskbar along the bottom, Windows 7 style: the Start orb on the left,
// pinned and running apps as big icons, the tray and a two-line clock on the
// right, and a "show desktop" strip in the far corner.
// Next to the orb sits a Windows 8.1 style full-screen Start screen
// (Application Dashboard), also on Meta+S. Tapping Meta opens the orb menu.

var WALLPAPER = "file:///usr/share/wallpapers/WindBlows/contents/images/3840x2160.jpg";

var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    var desktop = desktopsArray[j];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", WALLPAPER);
}

var panel = new Panel;
panel.location = "bottom";
panel.floating = false;           // Windows taskbars touch the screen edge
panel.opacity = "translucent";    // always glass, like Windows 7
// About 40 px at 100% scale, the Windows 7 taskbar height.
panel.height = 2 * Math.ceil(gridUnit * 2.3 / 2);

function has(plugin) {
    return knownWidgetTypes.indexOf(plugin) !== -1;
}

// Start orb: Kickoff laid out like the Windows 7 Start menu (programs list on
// the left, places on the right, labelled power buttons). Meta opens it,
// because Plasma opens the first launcher it finds.
var start = panel.addWidget("org.kde.plasma.kickoff");
start.currentConfigGroup = ["General"];
start.writeConfig("icon", "windblows-start");
start.writeConfig("favoritesDisplay", 1);       // list, not grid
start.writeConfig("applicationsDisplay", 1);    // list
start.writeConfig("paneSwap", true);            // programs left, categories right
start.writeConfig("showActionButtonCaptions", true);

// Start screen: the Windows 8.1 full-screen tiles view.
if (has("org.kde.plasma.kickerdash")) {
    var startScreen = panel.addWidget("org.kde.plasma.kickerdash");
    startScreen.currentConfigGroup = ["General"];
    startScreen.writeConfig("icon", "windblows-start-screen");
    startScreen.globalShortcut = "Meta+S";
}

// Taskbar: pinned apps first, running apps join them, grouped by program.
var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "preferred://browser",
    "preferred://filemanager",
    "applications:steam.desktop",
    "applications:io.github.kolunmi.Bazaar.desktop",
    "applications:io.github.ublue_os.yafti_gtk.desktop"
]);

panel.addWidget("org.kde.plasma.marginsseparator");

// Input method widget for languages that need one (same list as Plasma's
// default panel).
var langIds = ["as", "bn", "bo", "brx", "doi", "gu", "hi", "ja", "kn", "ko",
               "kok", "ks", "lep", "mai", "ml", "mni", "mr", "ne", "or", "pa",
               "sa", "sat", "sd", "si", "ta", "te", "th", "ur", "vi", "zh_CN",
               "zh_TW"];
if (langIds.indexOf(languageId) !== -1) {
    panel.addWidget("org.kde.plasma.kimpanel");
}

panel.addWidget("org.kde.plasma.systemtray");

// Clock: time above the date, like Windows 7 and 8.1.
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", 2);      // below the time
clock.writeConfig("dateFormat", "shortDate");

// The sliver in the corner that shows the desktop (Windows 7 "peek").
panel.addWidget("org.kde.plasma.showdesktop");
