# Writes the access rules and networks of a NetBird account to dokumentation.md.
# Only reads, only the paths at the end. For Windows PowerShell 5.1 and PowerShell 7.
# Keep this file free of umlauts: Windows PowerShell 5.1 would read them wrongly.
param(
    [string]$Url = 'https://api.netbird.io',
    [string]$TokenFile = 'netbird-token.txt',
    [string]$Output = 'dokumentation.md',
    [ValidateSet('de', 'en')][string]$Language = 'de'
)
$ErrorActionPreference = 'Stop'
# From version 2 on, a field the answer lacks ends the script; "Maybe" reads the ones
# that may be missing.
Set-StrictMode -Version 2
$ProgressPreference = 'SilentlyContinue'
# The newest TLS version Windows offers, also in Windows PowerShell 5.1.
[Net.ServicePointManager]::SecurityProtocol = 'SystemDefault'
if ($Url -notlike 'https://*') { throw '-Url must start with https://' }

$texts = @{
    de = @{
        rules = 'Eingeschaltete Regeln'; off = 'Ausgeschaltete Regeln'
        networks = 'Netze und Ressourcen'; routers = 'Routing-Peers'
        routes = 'Network Routes'; checks = 'Posture-Checks'
        rule = 'Regel'; from = 'Von'; to = 'Nach'; ports = 'Protokoll und Ports'
        direction = 'Richtung'; action = 'Wirkung'; network = 'Netz'
        resource = 'Ressource'; type = 'Typ'; address = 'Adresse'; groups = 'Gruppen'
        state = 'Status'; peer = 'Routing-Peer'; metric = 'Metrik'
        masquerade = 'Masquerading'; route = 'Route'; access = 'Zugriff nur'
        check = 'Posture-Check'; condition = 'Bedingung'
        both = 'beide'; one = 'eine'; accept = 'erlaubt'; drop = 'gesperrt'
        on = 'ein'; disabled = 'aus'; yes = 'ja'; no = 'nein'; none = 'keine'
        all = 'alle'; as = 'als'; min = 'mindestens'; allow = 'erlaubt'; deny = 'gesperrt'
        place = 'Ort'; ranges = 'Adressen'; process = 'Prozess'; ca = 'Zertifikat einer CA'
        exits = 'Exit Nodes'; exit = 'Exit Node'; auto = 'Von selbst gew' + [char]0xE4 + 'hlt'
    }
    en = @{
        rules = 'Enabled rules'; off = 'Disabled rules'
        networks = 'Networks and resources'; routers = 'Routing peers'
        routes = 'Network routes'; checks = 'Posture checks'
        rule = 'Rule'; from = 'From'; to = 'To'; ports = 'Protocol and ports'
        direction = 'Direction'; action = 'Effect'; network = 'Network'
        resource = 'Resource'; type = 'Type'; address = 'Address'; groups = 'Groups'
        state = 'State'; peer = 'Routing peer'; metric = 'Metric'
        masquerade = 'Masquerading'; route = 'Route'; access = 'Access only'
        check = 'Posture check'; condition = 'Condition'
        both = 'both'; one = 'one'; accept = 'allowed'; drop = 'blocked'
        on = 'on'; disabled = 'off'; yes = 'yes'; no = 'no'; none = 'none'
        all = 'all'; as = 'as'; min = 'at least'; allow = 'allowed'; deny = 'blocked'
        place = 'place'; ranges = 'addresses'; process = 'process'; ca = 'certificate of a CA'
        exits = 'Exit nodes'; exit = 'Exit node'; auto = 'Selected by itself'
    }
}
$t = $texts[$Language]

# Text that has to be there: an answer without it ends the script.
function Need($value, [string]$what) {
    if ($null -eq $value) { throw "The answer lacks: $what" }
    $value
}

# A field that may be missing.
function Maybe($entry, [string]$name) {
    $field = $entry.PSObject.Properties[$name]
    if ($field) { $field.Value }
}

# Names are plain text in the documentation, never Markdown: every punctuation mark
# gets a backslash, "&" and "<" become entities.
function Plain($value) {
    # Spaces of any kind as one kind; control and invisible marks as "?", or a name could
    # turn the text around or stop every delivery.
    $text = [string](Need $value 'a value this script needs') -replace '[\t\n\v\f\r\x85\p{Z}]+', ' '
    $text = ($text -replace '[\p{Cc}\p{Cf}]', '?').Trim(' ')
    if ($text.Length -gt 300) {
        # Never half of a character that takes two places.
        $text = $text.Substring(0, $(if ([char]::IsHighSurrogate($text[299])) { 299 } else { 300 }))
    }
    ($text -replace '([!"#$%''()*+,\-./:=>?@\[\\\]^_`{|}~])', '\$1').Replace('&', '&amp;').Replace('<', '&lt;')
}

# Sorted the same way on every system, so that the same state gives the same text.
function Sorted($values) {
    [string[]]$list = @($values | Where-Object { $null -ne $_ })
    [Array]::Sort($list, [StringComparer]::Ordinal)
    $list
}

function Listed($values) {
    $list = @(Sorted @($values | ForEach-Object { Plain $_ }))
    if ($list.Count) { $list -join ', ' } else { $t.none }
}

function Section([string]$title, [string[]]$keys, $rows) {
    $lines = @(Sorted $rows)
    $out = @(('### ' + $t[$title]), '')
    if ($lines.Count) {
        $out += '| ' + (($keys | ForEach-Object { $t[$_] }) -join ' | ') + ' |'
        $out += '|' + (' --- |' * $keys.Count)
        $out += $lines
    } else { $out += $t.none }
    $out -join "`n"
}

function Row([string[]]$cells) { '| ' + ($cells -join ' | ') + ' |' }
function State($entry) { if (Need $entry.enabled 'enabled') { $t.on } else { $t.disabled } }
function YesNo($value) { if (Need $value 'a yes or no') { $t.yes } else { $t.no } }
function NameOf($names, [string]$id) { if ($names.ContainsKey($id)) { $names[$id] } else { $id } }
function GroupNames($ids) { @($ids | Where-Object { $_ } | ForEach-Object { NameOf $groupNames $_ }) }

function Ends($groups, $single) {
    $found = @($groups | Where-Object { $_ } | ForEach-Object { $_.name })
    if ($single) {
        $found += if ($names.ContainsKey($single.id)) { $names[$single.id] } else { "$($single.type) $($single.id)" }
    }
    Listed $found
}

function Gateway($entry) {
    $found = @(GroupNames (Maybe $entry 'peer_groups'))
    $peer = Maybe $entry 'peer'
    if ($peer) { $found += NameOf $names $peer }
    Listed $found
}

function PortsOf($rule) {
    $ports = @(Maybe $rule 'ports' | Where-Object { $_ })
    foreach ($span in @(Maybe $rule 'port_ranges' | Where-Object { $_ })) {
        $ports += if ($span.start -eq $span.end) { "$($span.start)" } else { "$($span.start)-$($span.end)" }
    }
    $protocol = Need $rule.protocol 'protocol'
    $text = if ($protocol -eq 'all') { $t.all } else { Plain $protocol.ToUpperInvariant() }
    if ($ports.Count) { $text += ' ' + (($ports | ForEach-Object { Plain $_ }) -join ', ') }
    $logins = @()
    $allowed = Maybe $rule 'authorized_groups'
    if ($allowed) {
        foreach ($entry in $allowed.PSObject.Properties) {
            $name = Plain (NameOf $groupNames $entry.Name)
            $logins += if (@($entry.Value | Where-Object { $_ }).Count) { "$name $($t.as) $(Listed $entry.Value)" } else { $name }
        }
    }
    if ($logins.Count) { $text += ' (' + (@(Sorted $logins) -join '; ') + ')' }
    $text
}

function Conditions($checks) {
    $found = @()
    foreach ($entry in $checks.PSObject.Properties) {
        $check = $entry.Value
        if ($null -eq $check) { continue }
        switch ($entry.Name) {
            'nb_version_check' { $found += "NetBird $($t.min) $(Plain $check.min_version)" }
            'os_version_check' {
                foreach ($system in $check.PSObject.Properties) {
                    if ($system.Value) {
                        $version = Maybe $system.Value 'min_version'
                        if (-not $version) { $version = $system.Value.min_kernel_version }
                        $found += "$(Plain $system.Name) $($t.min) $(Plain $version)"
                    }
                }
            }
            'geo_location_check' {
                $places = @($check.locations | ForEach-Object { "$($_.country_code) $(Maybe $_ 'city_name')" })
                $found += "$($t.place) $(Need $t[$check.action] 'a known action'): $(Listed $places)"
            }
            'peer_network_range_check' { $found += "$($t.ranges) $(Need $t[$check.action] 'a known action'): $(Listed $check.ranges)" }
            'process_check' {
                if (-not @($check.processes).Count) { $found += "$($t.process): $($t.none)" }
                foreach ($process in $check.processes) {
                    $paths = @($process.PSObject.Properties | Where-Object { $_.Value } | ForEach-Object { $_.Value })
                    $found += "$($t.process): $(Listed $paths)"
                }
            }
            'certificate_check' { $found += "$($t.ca) ($(@($check.ca_certificates).Count))" }
            # Newer than this script: named, so that nothing is left out in silence.
            default { $found += Plain $entry.Name }
        }
    }
    if ($found.Count) { @(Sorted $found) -join '; ' } else { $t.none }
}

$token = "$(Get-Content -Raw $TokenFile)".Trim()
if ($token -notmatch '\A[A-Za-z0-9_.\-]+\z') { throw "${TokenFile}: expected one line with the token" }
$headers = @{ Authorization = "Token $token"; Accept = 'application/json' }
# Newer versions would turn a name that looks like a date into one.
$asText = @{}
if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) { $asText.DateKind = 'String' }

function Get-Api([string]$path) {
    # No redirects: the token goes to the given address only.
    $answer = Invoke-WebRequest -UseBasicParsing -Uri ($Url.TrimEnd('/') + '/api/' + $path) `
        -Headers $headers -MaximumRedirection 0 -TimeoutSec 60
    if ($answer.StatusCode -ne 200) { throw "Status $($answer.StatusCode) for $path" }
    $json = [Text.Encoding]::UTF8.GetString($answer.RawContentStream.ToArray())
    # An empty list may come as null; anything else is no list of NetBird's.
    if ($json.Trim() -eq 'null') { return }
    if (-not $json.TrimStart().StartsWith('[')) { throw "The answer to $path is no list" }
    # Windows PowerShell 5.1 returns a list as one object; this takes it apart.
    ConvertFrom-Json $json @asText | ForEach-Object { $_ }
}

# Any failure ends the script before the file is written: half an answer would read as
# if rules had been removed.
$networks = @(Get-Api 'networks')
$inside = @{}
foreach ($network in $networks) {
    $id = Need $network.id 'id'
    $inside[$id] = @{
        resources = @(Get-Api "networks/$id/resources")
        routers = @(Get-Api "networks/$id/routers")
    }
}
$policies = @(Get-Api 'policies')
$groups = @(Get-Api 'groups')
$checks = @(Get-Api 'posture-checks')
$routes = @(Get-Api 'routes')
$exits = @(); $hasExits = $true
try { $exits = @(Get-Api 'exit-nodes') } catch {
    # A server of an older version has none; every other failure ends the script.
    $response = Maybe $_.Exception 'Response'
    if (-not $response -or [int]$response.StatusCode -ne 404) { throw }
    $hasExits = $false
}

# Names of single devices appear only where a rule or a router names that device.
$groupNames = @{}; $names = @{}; $checkNames = @{}
foreach ($group in $groups) {
    $groupNames[$group.id] = $group.name
    foreach ($peer in @($group.peers | Where-Object { $_ })) { $names[$peer.id] = $peer.name }
}
foreach ($network in $networks) {
    foreach ($entry in $inside[$network.id].resources) { $names[$entry.id] = $entry.name }
}
foreach ($entry in $exits) { $names[$entry.id] = $entry.name }
foreach ($check in $checks) { $checkNames[$check.id] = $check.name }

$enabled = @(); $disabled = @()
foreach ($policy in $policies) {
    $rules = @(Need $policy.rules 'rules')
    foreach ($rule in $rules) {
        $name = Plain (Need $policy.name 'name')
        if ($rules.Count -gt 1) { $name += ': ' + (Plain $rule.name) }
        $required = @($policy.source_posture_checks | Where-Object { $_ } | ForEach-Object { NameOf $checkNames $_ })
        $row = Row @(
            $name
            (Ends (Maybe $rule 'sources') (Maybe $rule 'sourceResource'))
            (Ends (Maybe $rule 'destinations') (Maybe $rule 'destinationResource'))
            (PortsOf $rule)
            $(if (Need $rule.bidirectional 'bidirectional') { $t.both } else { $t.one })
            (Need $t[(Need $rule.action 'action')] 'a known action')
            (Listed $required)
        )
        if ((Need $policy.enabled 'enabled') -and (Need $rule.enabled 'enabled')) { $enabled += $row } else { $disabled += $row }
    }
}

$resources = @(); $routers = @()
foreach ($network in $networks) {
    $name = Plain $network.name
    foreach ($entry in $inside[$network.id].resources) {
        $members = @($entry.groups | Where-Object { $_ } | ForEach-Object { $_.name })
        $resources += Row @($name, (Plain $entry.name), (Plain $entry.type), (Plain $entry.address), (Listed $members), (State $entry))
    }
    if (-not $inside[$network.id].resources.Count) { $resources += Row @($name, $t.none, '', '', '', '') }
    foreach ($entry in $inside[$network.id].routers) {
        $routers += Row @($name, (Gateway $entry), (Plain $entry.metric), (YesNo $entry.masquerade), (State $entry))
    }
}
$conditions = @($checks | ForEach-Object { Row @((Plain $_.name), (Conditions $_.checks)) })

$columns = 'rule', 'from', 'to', 'ports', 'direction', 'action', 'check'
$parts = @(
    (Section 'rules' $columns $enabled)
    (Section 'off' $columns $disabled)
    (Section 'networks' @('network', 'resource', 'type', 'address', 'groups', 'state') $resources)
    (Section 'routers' @('network', 'peer', 'metric', 'masquerade', 'state') $routers)
    (Section 'checks' @('check', 'condition') $conditions)
)
if ($hasExits) {
    $rows = @(foreach ($entry in $exits) {
        $peers = @(foreach ($peer in $entry.peers) {
            $off = if (Need $peer.enabled 'enabled') { '' } else { ", $($t.disabled)" }
            "$(NameOf $names $peer.peer_id) ($($t.metric) $($peer.metric)$off)"
        })
        Row @((Plain $entry.name), (Listed $peers), (YesNo $entry.auto_apply), (State $entry))
    })
    $parts += Section 'exits' @('exit', 'peer', 'auto', 'state') $rows
}
if ($routes.Count) {
    $rows = @(foreach ($route in $routes) {
        $target = Maybe $route 'domains'
        if (-not $target) { $target = @([string](Maybe $route 'network')) }
        Row @((Plain $route.network_id), (Listed $target), (Gateway $route), (Listed @(GroupNames $route.groups)),
            (Listed @(GroupNames (Maybe $route 'access_control_groups'))), (Plain $route.metric), (YesNo $route.masquerade), (State $route))
    })
    $parts += Section 'routes' @('route', 'address', 'peer', 'groups', 'access', 'metric', 'masquerade', 'state') $rows
}
$file = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
[IO.File]::WriteAllText($file, ($parts -join "`n`n") + "`n", (New-Object Text.UTF8Encoding $false))
