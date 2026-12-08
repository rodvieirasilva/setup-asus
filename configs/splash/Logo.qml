import QtQuick

// RJ branding for the Omarchy splash and login screens, replacing the
// Omarchy wordmark. setup-asus.sh installs this over a symlinked copy of the
// stock UI in /usr/local/share/rj-splash/ui, keeping the same interface the
// stock Logo.qml exposes to Splash.qml (width, height and color).
Item {
  id: logo

  // Splash.qml sets the theme accent here; the RJ image carries its own colors.
  property color color

  Image {
    anchors.fill: parent
    source: "file:///usr/local/share/rj-splash/logo.png"
    fillMode: Image.PreserveAspectFit
    smooth: true
  }
}
