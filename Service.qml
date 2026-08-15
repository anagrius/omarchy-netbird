import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Model.js" as Model

Item {
  id: root

  property var settings: ({})

  property bool installed: false
  property bool running: false
  property bool needsLogin: false
  property bool refreshing: false
  property int desiredState: -1
  readonly property bool active: desiredState === -1 ? running : desiredState === 1
  readonly property bool busy: actionProcess.running || loginProcess.running || profileProcess.running || networkProcess.running

  property string daemonStatus: "Unknown"
  property string statusText: "Checking…"
  property string selfName: ""
  property string selfFqdn: ""
  property string selfIp: ""
  property string profileName: ""
  property string cliVersion: ""
  property string daemonVersion: ""
  property bool kernelInterface: false
  property int wireguardPort: 0
  property bool quantumResistance: false
  property bool lazyConnection: false
  property int connectedPeers: 0
  property int totalPeers: 0
  property var peers: []
  property int relaysAvailable: 0
  property int relaysTotal: 0
  property bool managementConnected: false
  property string managementUrl: ""
  property string managementError: ""
  property bool signalConnected: false
  property string signalUrl: ""
  property string signalError: ""
  property var dnsServers: []
  property var events: []
  property int forwardingRules: 0
  property string sessionExpiresAt: ""
  property bool sshEnabled: false
  property var profiles: []
  property var networks: []
  property string switchingProfile: ""
  property string changingNetwork: ""
  property string actionStatus: ""
  property string lastError: ""

  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 15, 5, 3600)
  readonly property string adminUrl: stringSetting("adminUrl", "https://app.netbird.io/peers")

  property string statusOutput: ""
  property string statusError: ""
  property string profilesOutput: ""
  property string profilesError: ""
  property string networksOutput: ""
  property string networksError: ""
  property string actionOutput: ""
  property string actionError: ""
  property string loginOutput: ""
  property string loginError: ""
  property string profileOutput: ""
  property string profileError: ""
  property string networkOutput: ""
  property string networkError: ""
  property double lastAuxRefreshMs: 0

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function intSetting(name, fallback, min, max) {
    var value = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(value)) value = fallback
    return Math.max(min, Math.min(max, value))
  }

  function stringSetting(name, fallback) {
    var value = String(setting(name, fallback) || "").trim()
    return value === "" ? fallback : value
  }

  function elide(text) {
    var value = String(text || "").replace(/\s+/g, " ").trim()
    return value.length > 180 ? value.substring(0, 177) + "…" : value
  }

  function resetUnavailable(message) {
    running = false
    desiredState = -1
    daemonStatus = "Unavailable"
    statusText = message || "Disconnected"
    selfName = ""
    selfFqdn = ""
    selfIp = ""
    connectedPeers = 0
    totalPeers = 0
    peers = []
    relaysAvailable = 0
    relaysTotal = 0
    managementConnected = false
    signalConnected = false
    dnsServers = []
    events = []
  }

  function applyStatus(raw) {
    var parsed = Model.parseStatus(raw)
    if (!parsed.ok) {
      resetUnavailable(parsed.message || "Status error")
      lastError = parsed.error || "Failed to parse NetBird status"
      console.warn("netbird", lastError)
      return
    }
    if (parsed.unavailable) {
      resetUnavailable(parsed.message || "Disconnected")
      return
    }

    daemonStatus = parsed.daemonStatus
    running = parsed.running
    if (desiredState !== -1 && running === (desiredState === 1)) desiredState = -1
    needsLogin = parsed.needsLogin
    selfName = parsed.selfName
    selfFqdn = parsed.selfFqdn
    selfIp = parsed.selfIp
    profileName = parsed.profileName
    cliVersion = parsed.cliVersion
    daemonVersion = parsed.daemonVersion
    kernelInterface = parsed.kernelInterface
    wireguardPort = parsed.wireguardPort
    quantumResistance = parsed.quantumResistance
    lazyConnection = parsed.lazyConnection
    connectedPeers = parsed.connectedPeers
    totalPeers = parsed.totalPeers
    peers = parsed.peers
    relaysAvailable = parsed.relaysAvailable
    relaysTotal = parsed.relaysTotal
    managementConnected = parsed.managementConnected
    managementUrl = parsed.managementUrl
    managementError = parsed.managementError
    signalConnected = parsed.signalConnected
    signalUrl = parsed.signalUrl
    signalError = parsed.signalError
    dnsServers = parsed.dnsServers
    events = parsed.events
    forwardingRules = parsed.forwardingRules
    sessionExpiresAt = parsed.sessionExpiresAt
    sshEnabled = parsed.sshEnabled

    if (needsLogin) statusText = "Needs login"
    else if (running) statusText = "Connected"
    else statusText = daemonStatus || "Disconnected"
    lastError = ""
  }

  function refresh(forceAux) {
    if (!installed) {
      if (!whichProcess.running) {
        refreshing = true
        whichProcess.command = ["which", "netbird"]
        whichProcess.running = true
      }
      return
    }

    var launched = false
    if (!statusProcess.running) {
      statusOutput = ""
      statusError = ""
      refreshing = true
      statusProcess.command = ["netbird", "status", "--json"]
      statusProcess.running = true
      launched = true
    }

    var now = Date.now()
    if (forceAux === true || lastAuxRefreshMs === 0 || now - lastAuxRefreshMs > 60000) {
      lastAuxRefreshMs = now
      refreshProfiles()
    }
    if (active || forceAux === true) refreshNetworks()
    if (launched && !pollWatchdog.running) pollWatchdog.start()
  }

  function refreshProfiles() {
    if (!installed || profilesProcess.running) return
    profilesOutput = ""
    profilesError = ""
    profilesProcess.command = ["netbird", "profile", "list"]
    profilesProcess.running = true
  }

  function refreshNetworks() {
    if (!installed || networksProcess.running) return
    networksOutput = ""
    networksError = ""
    networksProcess.command = ["netbird", "networks", "list"]
    networksProcess.running = true
  }

  function toggleNetBird() {
    if (!installed || busy) return
    if (active) down()
    else up()
  }

  function down() {
    if (!installed || actionProcess.running) return
    desiredState = 0
    runAction(["netbird", "down"], "")
  }

  function up() {
    if (!installed || loginProcess.running) return
    desiredState = 1
    loginOutput = ""
    loginError = ""
    actionStatus = needsLogin ? "Starting NetBird login…" : "Connecting NetBird…"
    loginProcess.command = ["netbird", "up"]
    loginProcess.running = true
  }

  function runAction(command, label) {
    if (actionProcess.running) return
    actionOutput = ""
    actionError = ""
    actionStatus = label || ""
    actionProcess.command = command
    actionProcess.running = true
  }

  function switchProfile(profile) {
    var name = profile ? String(profile.name || profile.id || "") : ""
    if (!installed || name === "" || name === profileName || profileProcess.running) return
    switchingProfile = name
    profileOutput = ""
    profileError = ""
    actionStatus = "Switching to " + name + "…"
    profileProcess.command = ["netbird", "profile", "select", name]
    profileProcess.running = true
  }

  function toggleNetwork(network) {
    if (!installed || !active || !network || networkProcess.running) return
    var id = String(network.id || "")
    if (id === "") return
    changingNetwork = id
    networkOutput = ""
    networkError = ""
    actionStatus = (network.selected ? "Deselecting " : "Selecting ") + String(network.name || id) + "…"
    networkProcess.command = network.selected
      ? ["netbird", "networks", "deselect", id]
      : ["netbird", "networks", "select", "--append", id]
    networkProcess.running = true
  }

  function copyToClipboard(value) {
    var text = String(value || "")
    if (text === "") return
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(text) + " | wl-copy"])
  }

  function copyPeerIp(peer) {
    if (peer) copyToClipboard(peer.ip)
  }

  function copyPeerName(peer) {
    if (peer) copyToClipboard(peer.name)
  }

  function copyPeerFqdn(peer) {
    if (peer) copyToClipboard(peer.fqdn)
  }

  function openSsh(peer) {
    if (!peer || !peer.connected) return
    var target = String(peer.fqdn || peer.ip || "")
    if (target === "") return
    Quickshell.execDetached(["xdg-terminal-exec", "netbird", "ssh", "-t", target])
  }

  function openAdmin() {
    if (adminUrl !== "") Quickshell.execDetached(["omarchy-launch-browser", adminUrl])
  }

  function openLoginUrl(text) {
    var match = String(text || "").match(/https?:\/\/[^\s]+/)
    if (!match || !match[0]) return false
    Quickshell.execDetached(["omarchy-launch-browser", match[0]])
    return true
  }

  Timer {
    id: refreshTimer
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh(false)
  }

  Timer {
    id: startupRamp
    property int ticks: 0
    interval: 2000
    repeat: true
    running: true
    onTriggered: {
      ticks += 1
      if (root.running || ticks >= 15) running = false
      else root.refresh(false)
    }
  }

  Timer {
    id: delayedRefresh
    interval: 750
    repeat: false
    onTriggered: root.refresh(true)
  }

  Timer {
    id: pollWatchdog
    interval: 12000
    repeat: false
    onTriggered: {
      if (statusProcess.running) statusProcess.running = false
      if (profilesProcess.running) profilesProcess.running = false
      if (networksProcess.running) networksProcess.running = false
      root.refreshing = false
    }
  }

  Timer {
    id: messageTimer
    interval: 2600
    repeat: false
    onTriggered: root.actionStatus = ""
  }

  Process {
    id: whichProcess
    running: false
    command: []
    onExited: function(exitCode) {
      root.installed = exitCode === 0
      if (root.installed) root.refresh(true)
      else {
        root.refreshing = false
        root.resetUnavailable("Not installed")
      }
    }
  }

  Process {
    id: statusProcess
    running: false
    command: []
    stdout: StdioCollector { id: statusStdout; waitForEnd: true; onStreamFinished: root.statusOutput = text }
    stderr: StdioCollector { id: statusStderr; waitForEnd: true; onStreamFinished: root.statusError = text }
    onExited: function(exitCode) {
      root.refreshing = false
      var stdout = String(statusStdout.text || root.statusOutput || "")
      var stderr = String(statusStderr.text || root.statusError || "")
      if (exitCode === 0 || stdout.trim().charAt(0) === "{") root.applyStatus(stdout)
      else {
        root.resetUnavailable("Disconnected")
        root.lastError = root.elide(stderr || stdout)
      }
    }
  }

  Process {
    id: profilesProcess
    running: false
    command: []
    stdout: StdioCollector { id: profilesStdout; waitForEnd: true; onStreamFinished: root.profilesOutput = text }
    stderr: StdioCollector { id: profilesStderr; waitForEnd: true; onStreamFinished: root.profilesError = text }
    onExited: function(exitCode) {
      if (exitCode === 0) root.profiles = Model.parseProfiles(profilesStdout.text || root.profilesOutput)
    }
  }

  Process {
    id: networksProcess
    running: false
    command: []
    stdout: StdioCollector { id: networksStdout; waitForEnd: true; onStreamFinished: root.networksOutput = text }
    stderr: StdioCollector { id: networksStderr; waitForEnd: true; onStreamFinished: root.networksError = text }
    onExited: function(exitCode) {
      if (exitCode === 0) root.networks = Model.parseNetworks(networksStdout.text || root.networksOutput)
      else if (!root.active) root.networks = []
    }
  }

  Process {
    id: actionProcess
    running: false
    command: []
    stdout: StdioCollector { id: actionStdout; waitForEnd: true; onStreamFinished: root.actionOutput = text }
    stderr: StdioCollector { id: actionStderr; waitForEnd: true; onStreamFinished: root.actionError = text }
    onExited: function(exitCode) {
      var output = String(actionStderr.text || root.actionError || actionStdout.text || root.actionOutput || "")
      if (exitCode !== 0) {
        root.desiredState = -1
        root.lastError = root.elide(output || "NetBird command failed")
        root.actionStatus = root.lastError
        messageTimer.restart()
      } else {
        root.lastError = ""
        root.actionStatus = ""
      }
      delayedRefresh.restart()
    }
  }

  Process {
    id: loginProcess
    running: false
    command: []
    stdout: SplitParser { onRead: function(data) { root.loginOutput += String(data || "") + "\n" } }
    stderr: SplitParser { onRead: function(data) { root.loginError += String(data || "") + "\n" } }
    onExited: function(exitCode) {
      var output = String(root.loginOutput || "") + "\n" + String(root.loginError || "")
      if (exitCode !== 0) {
        root.desiredState = -1
        root.openLoginUrl(output)
        root.lastError = root.elide(output || "netbird up failed")
        root.actionStatus = root.lastError
        messageTimer.restart()
      } else {
        root.lastError = ""
        root.actionStatus = ""
      }
      delayedRefresh.restart()
    }
  }

  Process {
    id: profileProcess
    running: false
    command: []
    stdout: StdioCollector { id: profileStdout; waitForEnd: true; onStreamFinished: root.profileOutput = text }
    stderr: StdioCollector { id: profileStderr; waitForEnd: true; onStreamFinished: root.profileError = text }
    onExited: function(exitCode) {
      var output = String(profileStderr.text || root.profileError || profileStdout.text || root.profileOutput || "")
      if (exitCode !== 0) {
        root.lastError = root.elide(output || "Profile switch failed")
        root.actionStatus = root.lastError
      } else {
        root.lastError = ""
        root.actionStatus = "Profile switched"
        root.lastAuxRefreshMs = 0
      }
      root.switchingProfile = ""
      messageTimer.restart()
      delayedRefresh.restart()
    }
  }

  Process {
    id: networkProcess
    running: false
    command: []
    stdout: StdioCollector { id: networkStdout; waitForEnd: true; onStreamFinished: root.networkOutput = text }
    stderr: StdioCollector { id: networkStderr; waitForEnd: true; onStreamFinished: root.networkError = text }
    onExited: function(exitCode) {
      var output = String(networkStderr.text || root.networkError || networkStdout.text || root.networkOutput || "")
      if (exitCode !== 0) {
        root.lastError = root.elide(output || "Network selection failed")
        root.actionStatus = root.lastError
      } else {
        root.lastError = ""
        root.actionStatus = "Network selection updated"
      }
      root.changingNetwork = ""
      messageTimer.restart()
      delayedRefresh.restart()
    }
  }
}
