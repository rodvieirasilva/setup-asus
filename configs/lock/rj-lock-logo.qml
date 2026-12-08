  // RJ lock logo (added by ~/dev/setup-asus/setup-asus.sh)
  Image {
    id: rjLockLogo
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: -160
    width: Math.min(560, parent.width * 0.55)
    height: width * 240 / 800
    source: "file:///usr/local/share/rj-splash/logo.png"
    fillMode: Image.PreserveAspectFit
    smooth: true
  }
