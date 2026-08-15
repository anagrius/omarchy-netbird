import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  moduleName: "anagrius.netbird"
  ipcTarget: "anagrius.netbird"
  manageIpc: false

  property string focusSection: "header"
  property int profileIndex: 0
  property int networkIndex: 0
  property int peerIndex: 0
  property bool cursorActive: false
  property bool copyMenuOpen: false
  property bool showAllPeers: false
  property int phraseIndex: 0

  readonly property var activePhrases: [
    "Flocking packets",
    "Guarding the wire",
    "Mapping the mesh",
    "Routing privately",
    "Watching the flock",
    "Feathering tunnels",
    "Keeping peers close",
    "Crossing networks"
  ]
  readonly property string heroPhrase: activePhrases[phraseIndex % activePhrases.length]
  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property color faint: Qt.darker(foreground, 1.95)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, Color.accent) : "transparent"
  readonly property color selectedFill: bar ? Style.selectedFillFor(bar.foreground, Color.accent) : "transparent"
  readonly property color iconColor: netbird.active ? foreground : dim
  readonly property color barIconColor: netbird.active ? barForeground : Qt.darker(barForeground, 1.55)
  readonly property bool headerHasCursor: cursorActive && focusSection === "header" && netbird.installed
  readonly property bool showProfiles: netbird.profiles.length > 1
  readonly property bool showNetworks: netbird.active && netbird.networks.length > 0
  readonly property var visiblePeers: displayPeers()
  readonly property bool showPeers: netbird.active && visiblePeers.length > 0
  readonly property string toggleHint: netbird.active ? "Turn NetBird off" : (netbird.needsLogin ? "Authorize this device" : "Turn NetBird on")

  function displayPeers() {
    var result = []
    for (var i = 0; i < netbird.peers.length; i++) {
      var peer = netbird.peers[i]
      if (showAllPeers || peer.connected || peer.connecting) result.push(peer)
    }
    return result
  }

  function selectedProfile() {
    if (netbird.profiles.length === 0) return null
    return netbird.profiles[Math.max(0, Math.min(profileIndex, netbird.profiles.length - 1))]
  }

  function selectedNetwork() {
    if (netbird.networks.length === 0) return null
    return netbird.networks[Math.max(0, Math.min(networkIndex, netbird.networks.length - 1))]
  }

  function selectedPeer() {
    if (visiblePeers.length === 0) return null
    return visiblePeers[Math.max(0, Math.min(peerIndex, visiblePeers.length - 1))]
  }

  function firstSectionAfterHeader() {
    if (showProfiles) return "profiles"
    if (showNetworks) return "networks"
    if (showPeers) return "peers"
    return "header"
  }

  function previousSection(section) {
    if (section === "peers") {
      if (showNetworks) return "networks"
      if (showProfiles) return "profiles"
    }
    if (section === "networks" && showProfiles) return "profiles"
    return "header"
  }

  function nextSection(section) {
    if (section === "profiles") {
      if (showNetworks) return "networks"
      if (showPeers) return "peers"
    }
    if (section === "networks" && showPeers) return "peers"
    return section
  }

  function ensureCursor() {
    profileIndex = Math.max(0, Math.min(profileIndex, Math.max(0, netbird.profiles.length - 1)))
    networkIndex = Math.max(0, Math.min(networkIndex, Math.max(0, netbird.networks.length - 1)))
    peerIndex = Math.max(0, Math.min(peerIndex, Math.max(0, visiblePeers.length - 1)))
    if (focusSection === "profiles" && !showProfiles) focusSection = firstSectionAfterHeader()
    if (focusSection === "networks" && !showNetworks) focusSection = showPeers ? "peers" : (showProfiles ? "profiles" : "header")
    if (focusSection === "peers" && !showPeers) focusSection = showNetworks ? "networks" : (showProfiles ? "profiles" : "header")
    if (focusSection === "details" && !netbird.active) focusSection = firstSectionAfterHeader()
  }

  function moveCursor(dx, dy) {
    cursorActive = true
    ensureCursor()
    if (dy === 0) return
    if (focusSection === "header") {
      if (dy > 0) focusSection = firstSectionAfterHeader()
    } else if (focusSection === "profiles") {
      if (dy < 0) {
        if (profileIndex > 0) profileIndex--
        else focusSection = "header"
      } else if (profileIndex < netbird.profiles.length - 1) profileIndex++
      else focusSection = nextSection("profiles")
    } else if (focusSection === "networks") {
      if (dy < 0) {
        if (networkIndex > 0) networkIndex--
        else focusSection = previousSection("networks")
      } else if (networkIndex < netbird.networks.length - 1) networkIndex++
      else focusSection = nextSection("networks")
    } else if (focusSection === "peers") {
      if (dy < 0) {
        if (peerIndex > 0) peerIndex--
        else focusSection = previousSection("peers")
      } else if (peerIndex < visiblePeers.length - 1) peerIndex++
      else focusSection = "details"
    } else if (focusSection === "details" && dy < 0) {
      if (showPeers) {
        focusSection = "peers"
        peerIndex = Math.max(0, visiblePeers.length - 1)
      } else if (showNetworks) {
        focusSection = "networks"
        networkIndex = Math.max(0, netbird.networks.length - 1)
      } else if (showProfiles) {
        focusSection = "profiles"
        profileIndex = Math.max(0, netbird.profiles.length - 1)
      } else focusSection = "header"
    }
    ensureCursor()
    scrollCursorIntoView()
  }

  function activateCursor() {
    ensureCursor()
    if (focusSection === "header") netbird.toggleNetBird()
    else if (focusSection === "profiles") netbird.switchProfile(selectedProfile())
    else if (focusSection === "networks") netbird.toggleNetwork(selectedNetwork())
    else if (focusSection === "peers") openSelectedPeerCopyMenu()
  }

  function scrollItemIntoView(item) {
    if (!panelFlick || !item) return
    Qt.callLater(function() {
      var margin = Style.space(6)
      var point = item.mapToItem(panelFlick.contentItem, 0, 0)
      var top = point.y
      var bottom = top + item.height
      var viewTop = panelFlick.contentY
      var viewBottom = viewTop + panelFlick.height
      var maxY = Math.max(0, panelFlick.contentHeight - panelFlick.height)
      if (top < viewTop + margin) panelFlick.contentY = Math.max(0, top - margin)
      else if (bottom > viewBottom - margin) panelFlick.contentY = Math.min(maxY, bottom + margin - panelFlick.height)
    })
  }

  function scrollCursorIntoView() {
    if (focusSection === "profiles" && profileColumn && profileIndex < profileColumn.children.length) scrollItemIntoView(profileColumn.children[profileIndex])
    else if (focusSection === "networks" && networkColumn && networkIndex < networkColumn.children.length) scrollItemIntoView(networkColumn.children[networkIndex])
    else if (focusSection === "peers" && peerColumn && peerIndex < peerColumn.children.length) scrollItemIntoView(peerColumn.children[peerIndex])
    else if (focusSection === "details" && panelFlick) Qt.callLater(function() {
      panelFlick.contentY = Math.max(0, panelFlick.contentHeight - panelFlick.height)
    })
  }

  function openSelectedPeerCopyMenu() {
    if (!peerColumn || peerIndex < 0 || peerIndex >= peerColumn.children.length) return
    var item = peerColumn.children[peerIndex]
    if (item && item.openCopyMenu) item.openCopyMenu()
  }

  function setProfileCursor(index) {
    cursorActive = true
    focusSection = "profiles"
    profileIndex = index
  }

  function setNetworkCursor(index) {
    cursorActive = true
    focusSection = "networks"
    networkIndex = index
  }

  function setPeerCursor(index) {
    cursorActive = true
    focusSection = "peers"
    peerIndex = index
  }

  function setHeaderCursor() {
    cursorActive = true
    focusSection = "header"
  }

  function formatDate(value) {
    var text = String(value || "")
    if (text === "") return "—"
    var date = new Date(text)
    if (isNaN(date.getTime())) return text
    return date.toLocaleString()
  }

  function dnsTitle(entry) {
    if (!entry) return "DNS"
    var domains = entry.domains instanceof Array ? entry.domains : []
    return domains.length > 0 ? domains.join(", ") : "All domains"
  }

  function dnsSubtitle(entry) {
    if (!entry) return ""
    var servers = entry.servers instanceof Array ? entry.servers : []
    return servers.join(", ")
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onOpenedChanged: if (opened) {
    cursorActive = false
    if (panelFlick) panelFlick.contentY = 0
    netbird.refresh(true)
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }
  onVisiblePeersChanged: ensureCursor()
  onShowProfilesChanged: ensureCursor()
  onShowNetworksChanged: ensureCursor()

  Service {
    id: netbird
    settings: root.settings
  }

  Connections {
    target: netbird
    function onProfilesChanged() { root.ensureCursor() }
    function onNetworksChanged() { root.ensureCursor() }
    function onPeersChanged() { root.ensureCursor() }
  }

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { netbird.refresh(true); return "ok" }
    function up(): string { netbird.up(); return "ok" }
    function down(): string { netbird.down(); return "ok" }
    function toggleNetBird(): string { netbird.toggleNetBird(); return "ok" }
    function status(): string { return netbird.statusText }
    function debugLayout(): string {
      return JSON.stringify({
        contentY: panelFlick.contentY,
        contentHeight: panelFlick.contentHeight,
        viewportHeight: panelFlick.height,
        columnImplicitHeight: column.implicitHeight,
        peerY: peerSection.y,
        peerHeight: peerSection.implicitHeight,
        dnsY: dnsSection.y,
        dnsHeight: dnsSection.implicitHeight,
        healthY: healthSection.y,
        healthHeight: healthSection.implicitHeight,
        eventsY: eventsSection.y,
        eventsHeight: eventsSection.implicitHeight
      })
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: Component {
      Item {
        NetBirdIcon {
          anchors.centerIn: parent
          iconSize: Style.space(12)
          color: root.barIconColor
          badgeColor: root.urgent
          crossed: !netbird.active && !netbird.needsLogin
          warning: netbird.needsLogin || (netbird.active && (!netbird.managementConnected || !netbird.signalConnected))
        }
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) netbird.toggleNetBird()
      else if (buttonCode === Qt.MiddleButton) netbird.refresh(true)
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(410))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(620))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: root.copyMenuOpen
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) {
        if (text === "t" || text === "T") netbird.toggleNetBird()
        else if (text === "r" || text === "R") netbird.refresh(true)
        else if (text === "o" || text === "O") netbird.openAdmin()
        else if (text === "c" || text === "C") netbird.copyPeerIp(root.selectedPeer())
        else if (text === "n" || text === "N") netbird.copyPeerName(root.selectedPeer())
        else if (text === "d" || text === "D") netbird.copyPeerFqdn(root.selectedPeer())
        else if (text === "s" || text === "S") netbird.openSsh(root.selectedPeer())
      }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          Item {
            id: header
            width: parent.width
            implicitHeight: hero.implicitHeight
            readonly property bool ringVisible: root.headerHasCursor
            function focusHero() { root.setHeaderCursor() }

            PanelHero {
              id: hero
              width: parent.width
              title: netbird.installed ? (netbird.selfName || "NetBird") : "NetBird"
              meta: netbird.active ? root.heroPhrase : (netbird.needsLogin ? "Authorization required" : "NetBird is disconnected")
              foreground: root.foreground
              fontFamily: root.fontFamily
              iconOpacity: netbird.active ? 1.0 : 0.5
              iconComponent: Component {
                NetBirdIcon {
                  iconSize: Style.font.display
                  color: root.iconColor
                  badgeColor: root.urgent
                  crossed: !netbird.active && !netbird.needsLogin
                  warning: netbird.needsLogin
                }
              }
              trailingControl: Component {
                ToggleSwitch {
                  visible: netbird.installed
                  checked: netbird.active
                  busy: netbird.busy
                  hasCursor: header.ringVisible
                  foreground: hero.foreground
                  onHovered: function(on) { if (on) header.focusHero() }
                  onToggled: netbird.toggleNetBird()

                  PanelToolTip {
                    visible: parent.containsMouse
                    text: root.toggleHint
                    fontFamily: hero.fontFamily
                  }
                }
              }
            }
          }

          Text {
            visible: netbird.actionStatus !== "" || netbird.lastError !== ""
            width: parent.width
            text: netbird.actionStatus !== "" ? netbird.actionStatus : netbird.lastError
            color: netbird.lastError !== "" && netbird.actionStatus === "" ? root.urgent : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          CursorSurface {
            visible: !netbird.installed
            width: parent.width
            implicitHeight: missingText.implicitHeight + Style.spacing.rowPaddingX
            foreground: root.foreground

            Text {
              id: missingText
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(12)
              text: "NetBird CLI is not installed or not on PATH."
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              wrapMode: Text.WordWrap
            }
          }

          GridLayout {
            visible: netbird.installed && netbird.active
            width: parent.width
            columns: 4
            columnSpacing: Style.space(8)
            rowSpacing: Style.space(4)

            StatCell { title: "PEERS"; value: netbird.connectedPeers + "/" + netbird.totalPeers }
            StatCell { title: "PROFILE"; value: netbird.profileName || "default" }
            StatCell { title: "RELAYS"; value: netbird.relaysAvailable + "/" + netbird.relaysTotal }
            StatCell { title: "IP"; value: netbird.selfIp || "—" }
          }

          RowLayout {
            visible: netbird.installed
            width: parent.width
            spacing: Style.space(6)

            Text {
              Layout.fillWidth: true
              text: netbird.selfFqdn || netbird.statusText
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            PanelActionButton {
              iconText: "󰖟"
              tooltipText: "Open NetBird admin console (o)"
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: netbird.openAdmin()
            }

            PanelActionButton {
              iconText: "󰑐"
              tooltipText: "Refresh (r)"
              foreground: root.foreground
              fontFamily: root.fontFamily
              enabled: !netbird.refreshing
              onClicked: netbird.refresh(true)
            }
          }

          PanelSeparator { visible: root.showProfiles; foreground: root.foreground }

          Column {
            visible: root.showProfiles
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader { text: "PROFILES"; foreground: root.foreground; fontFamily: root.fontFamily }

            Column {
              id: profileColumn
              width: parent.width
              spacing: Style.space(5)

              Repeater {
                model: netbird.profiles
                ProfileRow {
                  required property var modelData
                  required property int index
                  width: profileColumn.width
                  profile: modelData
                  rowIndex: index
                }
              }
            }
          }

          PanelSeparator { visible: root.showNetworks; foreground: root.foreground }

          Column {
            visible: root.showNetworks
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader { text: "NETWORKS"; foreground: root.foreground; fontFamily: root.fontFamily }

            Column {
              id: networkColumn
              width: parent.width
              spacing: Style.space(5)

              Repeater {
                model: netbird.networks
                NetworkRow {
                  required property var modelData
                  required property int index
                  width: networkColumn.width
                  network: modelData
                  rowIndex: index
                }
              }
            }
          }

          PanelSeparator { visible: netbird.installed && netbird.active; foreground: root.foreground }

          Column {
            id: peerSection
            visible: netbird.installed && netbird.active
            width: parent.width
            spacing: Style.space(8)

            RowLayout {
              width: parent.width

              PanelSectionHeader {
                Layout.fillWidth: true
                text: "PEERS"
                foreground: root.foreground
                fontFamily: root.fontFamily
              }

              Text {
                text: root.showAllPeers ? "CONNECTED" : "ALL (" + netbird.totalPeers + ")"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption

                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -Style.space(5)
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.showAllPeers = !root.showAllPeers
                    root.peerIndex = 0
                  }
                }
              }
            }

            Text {
              visible: root.visiblePeers.length === 0
              width: parent.width
              text: "No peers in this view."
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              horizontalAlignment: Text.AlignHCenter
            }

            Column {
              id: peerColumn
              visible: root.showPeers
              width: parent.width
              spacing: Style.space(5)

              Repeater {
                model: root.visiblePeers
                PeerRow {
                  required property var modelData
                  required property int index
                  width: peerColumn.width
                  peer: modelData
                  rowIndex: index
                }
              }
            }
          }

          PanelSeparator { visible: netbird.active && netbird.dnsServers.length > 0; foreground: root.foreground }

          Column {
            id: dnsSection
            visible: netbird.active && netbird.dnsServers.length > 0
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader { text: "MANAGED DNS"; foreground: root.foreground; fontFamily: root.fontFamily }

            Repeater {
              model: netbird.dnsServers
              InfoRow {
                required property var modelData
                width: parent.width
                glyph: modelData.enabled ? "󰇖" : "󰇘"
                title: root.dnsTitle(modelData)
                subtitle: root.dnsSubtitle(modelData)
                healthy: modelData.enabled && String(modelData.error || "") === ""
              }
            }
          }

          PanelSeparator { visible: netbird.active; foreground: root.foreground }

          Column {
            id: healthSection
            visible: netbird.active
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader { text: "SERVICE HEALTH"; foreground: root.foreground; fontFamily: root.fontFamily }

            InfoRow {
              width: parent.width
              glyph: "󰒍"
              title: "Management"
              subtitle: netbird.managementUrl || netbird.managementError || "Unavailable"
              healthy: netbird.managementConnected
            }
            InfoRow {
              width: parent.width
              glyph: "󰢼"
              title: "Signal"
              subtitle: netbird.signalUrl || netbird.signalError || "Unavailable"
              healthy: netbird.signalConnected
            }
            InfoRow {
              width: parent.width
              glyph: "󰑩"
              title: "WireGuard"
              subtitle: (netbird.kernelInterface ? "kernel" : "userspace") + (netbird.wireguardPort > 0 ? " · port " + netbird.wireguardPort : "")
              healthy: netbird.active
            }
            InfoRow {
              width: parent.width
              glyph: "󰿗"
              title: "Session"
              subtitle: "Expires " + root.formatDate(netbird.sessionExpiresAt)
              healthy: netbird.sessionExpiresAt !== ""
            }

            Text {
              width: parent.width
              text: "CLI " + (netbird.cliVersion || "—") + " · daemon " + (netbird.daemonVersion || "—") + " · " + netbird.forwardingRules + " forwarding rules"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
            }
          }

          PanelSeparator { visible: netbird.active && netbird.events.length > 0; foreground: root.foreground }

          Column {
            id: eventsSection
            visible: netbird.active && netbird.events.length > 0
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader { text: "RECENT EVENTS"; foreground: root.foreground; fontFamily: root.fontFamily }

            Repeater {
              model: netbird.events
              EventRow {
                required property var modelData
                width: parent.width
                eventData: modelData
              }
            }
          }
        }
      }
    }
  }

  Timer {
    id: phraseTimer
    interval: 2800
    running: root.opened && netbird.active
    repeat: true
    onTriggered: phraseSwap.restart()
  }

  SequentialAnimation {
    id: phraseSwap
    PropertyAnimation { target: hero; property: "metaOpacity"; to: 0.0; duration: 180; easing.type: Easing.OutQuad }
    ScriptAction { script: root.phraseIndex = (root.phraseIndex + 1) % root.activePhrases.length }
    PropertyAnimation { target: hero; property: "metaOpacity"; to: 1.0; duration: 260; easing.type: Easing.InQuad }
  }

  component StatCell: ColumnLayout {
    required property string title
    required property string value
    Layout.fillWidth: true
    spacing: Style.space(1)

    Text {
      Layout.fillWidth: true
      text: parent.title
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      horizontalAlignment: Text.AlignHCenter
    }
    Text {
      Layout.fillWidth: true
      text: parent.value
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      font.bold: true
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
    }
  }

  component ProfileRow: CursorSurface {
    id: profileRow
    property var profile: null
    property int rowIndex: 0
    readonly property bool currentProfile: profile && (profile.active === true || String(profile.name || "") === netbird.profileName)
    readonly property bool switching: profile && netbird.switchingProfile === String(profile.name || "")

    hasCursor: root.cursorActive && root.focusSection === "profiles" && root.profileIndex === rowIndex
    current: currentProfile || switching
    foreground: root.foreground
    fill: root.hoverFill
    currentFill: root.selectedFill
    implicitHeight: profileContent.implicitHeight + Style.spacing.xl

    RowLayout {
      id: profileContent
      anchors.fill: parent
      anchors.leftMargin: Style.space(9)
      anchors.rightMargin: Style.space(9)
      spacing: Style.space(8)

      Text {
        text: profileRow.switching ? "󰑓" : ""
        color: profileRow.currentProfile || profileRow.switching ? root.foreground : root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        Layout.preferredWidth: Style.space(22)
        horizontalAlignment: Text.AlignHCenter

        NumberAnimation on rotation {
          running: profileRow.switching
          from: 0; to: 360; duration: 900; loops: Animation.Infinite
        }
      }

      Text {
        Layout.fillWidth: true
        text: profile ? String(profile.name || "Profile") : "Profile"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: profileRow.currentProfile
        elide: Text.ElideRight
      }
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: root.setProfileCursor(profileRow.rowIndex)
      onClicked: netbird.switchProfile(profileRow.profile)
    }
  }

  component NetworkRow: CursorSurface {
    id: networkRow
    property var network: null
    property int rowIndex: 0
    readonly property bool selected: network && network.selected === true
    readonly property bool changing: network && netbird.changingNetwork === String(network.id || "")

    hasCursor: root.cursorActive && root.focusSection === "networks" && root.networkIndex === rowIndex
    current: selected || changing
    foreground: root.foreground
    fill: root.hoverFill
    currentFill: root.selectedFill
    implicitHeight: networkContent.implicitHeight + Style.spacing.lg

    RowLayout {
      id: networkContent
      anchors.fill: parent
      anchors.leftMargin: Style.space(9)
      anchors.rightMargin: Style.space(9)
      spacing: Style.space(8)

      Text {
        text: networkRow.changing ? "󰑓" : (networkRow.selected ? "󰄬" : "󰘶")
        color: networkRow.selected || networkRow.changing ? root.foreground : root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        Layout.preferredWidth: Style.space(22)
        horizontalAlignment: Text.AlignHCenter

        NumberAnimation on rotation {
          running: networkRow.changing
          from: 0; to: 360; duration: 900; loops: Animation.Infinite
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.space(1)

        Text {
          Layout.fillWidth: true
          text: network ? String(network.name || network.id || "Network") : "Network"
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: networkRow.selected
          elide: Text.ElideRight
        }
        Text {
          Layout.fillWidth: true
          text: network ? String(network.network || network.status || "") : ""
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }

      ToggleSwitch {
        checked: networkRow.selected
        busy: networkRow.changing
        foreground: root.foreground
        onToggled: netbird.toggleNetwork(networkRow.network)
      }
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton
      onContainsMouseChanged: if (containsMouse) root.setNetworkCursor(networkRow.rowIndex)
      onClicked: netbird.toggleNetwork(networkRow.network)
    }
  }

  component PeerRow: CursorSurface {
    id: peerRow
    property var peer: null
    property int rowIndex: 0
    property int copyIndex: 0
    readonly property string peerName: peer ? String(peer.name || "Unknown") : "Unknown"
    readonly property string peerIp: peer ? String(peer.ip || "") : ""
    readonly property string peerFqdn: peer ? String(peer.fqdn || "") : ""
    readonly property var copyOptions: {
      var options = []
      if (peerName !== "") options.push({ kind: "name", label: peerName })
      if (peerFqdn !== "") options.push({ kind: "fqdn", label: peerFqdn })
      if (peerIp !== "") options.push({ kind: "ip", label: peerIp })
      return options
    }

    hasCursor: root.cursorActive && root.focusSection === "peers" && root.peerIndex === rowIndex
    foreground: root.foreground
    implicitHeight: Math.max(peerContent.implicitHeight, copyButton.implicitHeight) + Style.spacing.rowPaddingX

    function openCopyMenu() {
      if (copyOptions.length === 0) return
      copyIndex = Math.max(0, Math.min(copyIndex, copyOptions.length - 1))
      copyPopup.open()
    }

    function moveCopyCursor(delta) {
      copyIndex = Math.max(0, Math.min(copyOptions.length - 1, copyIndex + delta))
    }

    function copyOption(kind) {
      if (kind === "name") netbird.copyPeerName(peer)
      else if (kind === "fqdn") netbird.copyPeerFqdn(peer)
      else if (kind === "ip") netbird.copyPeerIp(peer)
      copyPopup.close()
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton
      hoverEnabled: true
      cursorShape: Qt.ArrowCursor
      onContainsMouseChanged: if (containsMouse) root.setPeerCursor(peerRow.rowIndex)
    }

    RowLayout {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(9)
      anchors.rightMargin: Style.space(7)
      spacing: Style.space(8)

      Item {
        Layout.preferredWidth: Style.space(19)
        Layout.preferredHeight: Style.space(19)

        Text {
          anchors.centerIn: parent
          text: "󰌢"
          color: peer && peer.connected ? root.foreground : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.icon
        }

        Rectangle {
          width: Style.space(5)
          height: width
          radius: width / 2
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          color: peer && peer.connected ? root.foreground : (peer && peer.connecting ? root.urgent : root.faint)
        }
      }

      ColumnLayout {
        id: peerContent
        Layout.fillWidth: true
        spacing: Style.space(1)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(5)
          Text {
            Layout.fillWidth: true
            text: peerRow.peerName
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }
          Text {
            text: peer ? String(peer.status || "") : ""
            color: peer && peer.connected ? root.foreground : (peer && peer.connecting ? root.urgent : root.dim)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Text {
          Layout.fillWidth: true
          text: Model.connectionSummary(peer)
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Text {
          Layout.fillWidth: true
          visible: peer && peer.networks && peer.networks.length > 0
          text: peer && peer.networks ? peer.networks.join(", ") : ""
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }

      PanelActionButton {
        visible: peer && peer.connected
        iconText: "󰆍"
        tooltipText: "Open NetBird SSH (s)"
        foreground: root.foreground
        fontFamily: root.fontFamily
        Layout.alignment: Qt.AlignVCenter
        onClicked: netbird.openSsh(peerRow.peer)
      }

      PanelActionButton {
        id: copyButton
        iconText: "󰆏"
        tooltipText: "Copy peer details"
        foreground: root.foreground
        fontFamily: root.fontFamily
        enabled: peerRow.copyOptions.length > 0
        Layout.alignment: Qt.AlignVCenter
        onClicked: peerRow.openCopyMenu()
      }

      Popup {
        id: copyPopup
        x: copyButton.x + copyButton.width - width
        y: copyButton.y + copyButton.height + Style.space(4)
        width: Style.space(300)
        padding: 0
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onOpenedChanged: {
          root.copyMenuOpen = opened
          if (opened) Qt.callLater(function() { copyPopupContent.forceActiveFocus() })
          else if (root.opened) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
        }
        background: BorderSurface {
          color: Color.background
          borderSpec: Border.flat(root.dim, 1)
          radius: Style.cornerRadius
        }
        contentItem: Column {
          id: copyPopupContent
          width: parent.width
          focus: true
          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) { copyPopup.close(); event.accepted = true }
            else if (event.key === Qt.Key_Down || event.text === "j") { peerRow.moveCopyCursor(1); event.accepted = true }
            else if (event.key === Qt.Key_Up || event.text === "k") { peerRow.moveCopyCursor(-1); event.accepted = true }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
              if (peerRow.copyOptions.length > 0) peerRow.copyOption(peerRow.copyOptions[peerRow.copyIndex].kind)
              event.accepted = true
            }
          }

          Repeater {
            model: peerRow.copyOptions
            CopyChoice {
              required property var modelData
              required property int index
              width: parent.width
              label: String(modelData.label || "")
              selected: peerRow.copyIndex === index
              onHovered: peerRow.copyIndex = index
              onChosen: peerRow.copyOption(String(modelData.kind || ""))
            }
          }
        }
      }
    }
  }

  component CopyChoice: CursorSurface {
    id: copyChoice
    signal chosen()
    signal hovered()
    property string label: ""
    property bool selected: false

    foreground: root.foreground
    hasCursor: selected
    implicitHeight: Style.space(46)
    radius: 0

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: copyChoice.hovered()
      onClicked: copyChoice.chosen()
    }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: Style.space(12)
      anchors.rightMargin: Style.space(12)
      spacing: Style.space(10)

      Text {
        Layout.fillWidth: true
        text: copyChoice.label
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }
      Text { text: "󰆏"; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.icon }
    }
  }

  component InfoRow: RowLayout {
    required property string glyph
    required property string title
    property string subtitle: ""
    property bool healthy: true
    spacing: Style.space(8)

    Text {
      text: parent.glyph
      color: parent.healthy ? root.foreground : root.urgent
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      Layout.preferredWidth: Style.space(22)
      horizontalAlignment: Text.AlignHCenter
    }
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(1)
      Text {
        Layout.fillWidth: true
        text: parent.parent.title
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
      }
      Text {
        Layout.fillWidth: true
        visible: text !== ""
        text: parent.parent.subtitle
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
  }

  component EventRow: RowLayout {
    required property var eventData
    spacing: Style.space(8)

    Text {
      text: String(parent.eventData.severity || "INFO") === "ERROR" ? "󰅙" : "󰋼"
      color: String(parent.eventData.severity || "INFO") === "ERROR" ? root.urgent : root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      Layout.preferredWidth: Style.space(22)
      horizontalAlignment: Text.AlignHCenter
    }
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(1)
      Text {
        Layout.fillWidth: true
        text: String(parent.parent.eventData.message || "Event")
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }
      Text {
        Layout.fillWidth: true
        text: String(parent.parent.eventData.category || "SYSTEM") + " · " + root.formatDate(parent.parent.eventData.timestamp)
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
  }
}
