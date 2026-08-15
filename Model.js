function stringValue(value) {
  return value === undefined || value === null ? "" : String(value)
}

function firstAddress(value) {
  var text = stringValue(value)
  var slash = text.indexOf("/")
  return slash === -1 ? text : text.substring(0, slash)
}

function shortName(fqdn) {
  var text = stringValue(fqdn)
  if (text === "") return "Unknown"
  var dot = text.indexOf(".")
  return dot === -1 ? text : text.substring(0, dot)
}

function formatLatency(nanoseconds) {
  var ns = Number(nanoseconds || 0)
  if (!isFinite(ns) || ns <= 0) return "—"
  var ms = ns / 1000000
  if (ms < 1) return ms.toFixed(1) + " ms"
  if (ms < 100) return Math.round(ms) + " ms"
  return (ms / 1000).toFixed(1) + " s"
}

function formatBytes(value) {
  var bytes = Number(value || 0)
  if (!isFinite(bytes) || bytes <= 0) return "0 B"
  var units = ["B", "KB", "MB", "GB", "TB"]
  var index = 0
  while (bytes >= 1024 && index < units.length - 1) {
    bytes /= 1024
    index++
  }
  var digits = bytes >= 100 || index === 0 ? 0 : 1
  return bytes.toFixed(digits) + " " + units[index]
}

function statusRank(status) {
  var value = stringValue(status).toLowerCase()
  if (value === "connected") return 0
  if (value === "connecting") return 1
  if (value === "idle") return 2
  return 3
}

function normalizePeer(peer, index) {
  var raw = peer || {}
  var fqdn = stringValue(raw.fqdn)
  var status = stringValue(raw.status || "Unknown")
  var connectionType = stringValue(raw.connectionType || "-")
  return {
    id: stringValue(raw.publicKey || fqdn || index),
    name: shortName(fqdn),
    fqdn: fqdn,
    ip: firstAddress(raw.netbirdIp),
    status: status,
    connected: status.toLowerCase() === "connected",
    connecting: status.toLowerCase() === "connecting",
    connectionType: connectionType,
    direct: connectionType.toLowerCase() === "p2p",
    latency: Number(raw.latency || 0),
    latencyText: formatLatency(raw.latency),
    received: Number(raw.transferReceived || 0),
    sent: Number(raw.transferSent || 0),
    transferText: "↓ " + formatBytes(raw.transferReceived) + "  ↑ " + formatBytes(raw.transferSent),
    networks: raw.networks instanceof Array ? raw.networks : [],
    lastHandshake: stringValue(raw.lastWireguardHandshake),
    quantumResistance: raw.quantumResistance === true
  }
}

function normalizeDns(entry) {
  var raw = entry || {}
  return {
    servers: raw.servers instanceof Array ? raw.servers : [],
    domains: raw.domains instanceof Array ? raw.domains : [],
    enabled: raw.enabled !== false,
    error: stringValue(raw.error)
  }
}

function normalizeEvent(entry) {
  var raw = entry || {}
  return {
    id: stringValue(raw.id),
    severity: stringValue(raw.severity || "INFO"),
    category: stringValue(raw.category || "SYSTEM"),
    message: stringValue(raw.userMessage || raw.message),
    timestamp: stringValue(raw.timestamp)
  }
}

function parseStatus(raw) {
  var text = stringValue(raw).trim()
  if (text === "") return { ok: true, unavailable: true, message: "Disconnected" }

  try {
    var data = JSON.parse(text)
    var daemonStatus = stringValue(data.daemonStatus || "Unknown")
    var lowerStatus = daemonStatus.toLowerCase()
    var rawPeers = data.peers && data.peers.details instanceof Array ? data.peers.details : []
    var peers = []
    for (var i = 0; i < rawPeers.length; i++) peers.push(normalizePeer(rawPeers[i], i))
    peers.sort(function(a, b) {
      var rank = statusRank(a.status) - statusRank(b.status)
      return rank !== 0 ? rank : stringValue(a.name).localeCompare(stringValue(b.name))
    })

    var dnsServers = []
    var rawDns = data.dnsServers instanceof Array ? data.dnsServers : []
    for (var d = 0; d < rawDns.length; d++) dnsServers.push(normalizeDns(rawDns[d]))

    var events = []
    var rawEvents = data.events instanceof Array ? data.events : []
    for (var e = Math.max(0, rawEvents.length - 8); e < rawEvents.length; e++) events.push(normalizeEvent(rawEvents[e]))
    events.reverse()

    var relays = data.relays || {}
    var management = data.management || {}
    var signal = data.signal || {}
    var connected = Number((data.peers && data.peers.connected) || 0)
    var total = Number((data.peers && data.peers.total) || peers.length)

    return {
      ok: true,
      unavailable: false,
      daemonStatus: daemonStatus,
      running: lowerStatus === "connected",
      needsLogin: lowerStatus.indexOf("login") !== -1 || lowerStatus.indexOf("auth") !== -1,
      selfName: shortName(data.fqdn),
      selfFqdn: stringValue(data.fqdn),
      selfIp: firstAddress(data.netbirdIp),
      profileName: stringValue(data.profileName || "default"),
      cliVersion: stringValue(data.cliVersion),
      daemonVersion: stringValue(data.daemonVersion),
      kernelInterface: data.usesKernelInterface === true,
      wireguardPort: Number(data.wireguardPort || 0),
      quantumResistance: data.quantumResistance === true,
      lazyConnection: data.lazyConnectionEnabled === true,
      connectedPeers: connected,
      totalPeers: total,
      peers: peers,
      relaysAvailable: Number(relays.available || 0),
      relaysTotal: Number(relays.total || 0),
      managementConnected: management.connected === true,
      managementUrl: stringValue(management.url),
      managementError: stringValue(management.error),
      signalConnected: signal.connected === true,
      signalUrl: stringValue(signal.url),
      signalError: stringValue(signal.error),
      dnsServers: dnsServers,
      events: events,
      forwardingRules: Number(data.forwardingRules || 0),
      sessionExpiresAt: stringValue(data.sessionExpiresAt),
      sshEnabled: !!(data.sshServer && data.sshServer.enabled)
    }
  } catch (error) {
    return { ok: false, unavailable: true, message: "Status error", error: "Failed to parse NetBird status: " + error }
  }
}

function parseProfiles(raw) {
  var lines = stringValue(raw).split(/\r?\n/)
  var profiles = []
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (line === "" || /^NAME\s+ACTIVE$/i.test(line)) continue
    var active = /(?:✓|\*)\s*$/.test(line)
    var name = line.replace(/(?:✓|\*)\s*$/, "").trim()
    if (name !== "") profiles.push({ id: name, name: name, active: active })
  }
  return profiles
}

function parseNetworks(raw) {
  var lines = stringValue(raw).split(/\r?\n/)
  var networks = []
  var current = null

  function finish() {
    if (!current || current.id === "") return
    current.name = current.id
    networks.push(current)
  }

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    var idMatch = line.match(/^\s*-\s*ID:\s*(.+?)\s*$/)
    if (idMatch) {
      finish()
      current = { id: idMatch[1], name: idMatch[1], network: "", status: "Unknown", selected: false }
      continue
    }
    if (!current) continue
    var networkMatch = line.match(/^\s*Network:\s*(.+?)\s*$/)
    if (networkMatch) {
      current.network = networkMatch[1]
      continue
    }
    var statusMatch = line.match(/^\s*Status:\s*(.+?)\s*$/)
    if (statusMatch) {
      current.status = statusMatch[1]
      current.selected = statusMatch[1].toLowerCase() === "selected"
    }
  }
  finish()
  networks.sort(function(a, b) {
    if (a.selected !== b.selected) return a.selected ? -1 : 1
    return stringValue(a.name).localeCompare(stringValue(b.name))
  })
  return networks
}

function connectionSummary(peer) {
  if (!peer) return ""
  var parts = []
  if (peer.ip) parts.push(peer.ip)
  if (peer.connectionType && peer.connectionType !== "-") parts.push(peer.connectionType)
  if (peer.latencyText && peer.latencyText !== "—") parts.push(peer.latencyText)
  return parts.join(" · ")
}

if (typeof module !== "undefined") {
  module.exports = {
    firstAddress: firstAddress,
    shortName: shortName,
    formatLatency: formatLatency,
    formatBytes: formatBytes,
    normalizePeer: normalizePeer,
    parseStatus: parseStatus,
    parseProfiles: parseProfiles,
    parseNetworks: parseNetworks,
    connectionSummary: connectionSummary
  }
}
