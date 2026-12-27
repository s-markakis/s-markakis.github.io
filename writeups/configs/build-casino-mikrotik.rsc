# Build: The Casino Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-casino.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== FLOOR · step 1 · Two Departments, Two Routers =====
/system identity set name=FLOOR
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface vlan
add name=SLOTS vlan-id=10 interface=lan comment="slot machines"
add name=TABLES vlan-id=20 interface=lan comment="table systems"
add name=CAGE vlan-id=30 interface=lan comment="cash desk"
add name=HOTEL vlan-id=40 interface=lan comment="desk and offices"
add name=THINGS vlan-id=50 interface=lan comment="fish tank and friends"
add name=GUEST vlan-id=60 interface=lan comment="guest Wi-Fi"
add name=SYSTEM vlan-id=70 interface=lan comment="the casino system"
add name=GATE vlan-id=98 interface=lan comment="the change gate"
add name=IT vlan-id=99 interface=lan comment="the IT office"
/ip address
add address=10.80.10.1/24 interface=SLOTS
add address=10.80.20.1/24 interface=TABLES
add address=10.80.30.1/24 interface=CAGE
add address=10.80.40.1/24 interface=HOTEL
add address=10.80.50.1/24 interface=THINGS
add address=10.80.60.1/24 interface=GUEST
add address=10.80.70.1/24 interface=SYSTEM
add address=10.80.98.1/24 interface=GATE
add address=10.80.99.1/24 interface=IT
# ===== FLOOR · step 2 · The Floor =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 in-interface=GATE \
    src-address=10.80.98.10 comment="the gate may write"
add chain=input action=accept protocol=tcp dst-port=22 in-interface=IT comment="IT may look"
add chain=input action=accept protocol=icmp in-interface=IT
add chain=input action=accept protocol=udp dst-port=53 in-interface=GUEST
add chain=input action=accept protocol=udp dst-port=53 in-interface=HOTEL
add chain=input action=accept protocol=udp dst-port=53 in-interface=THINGS
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=SLOTS out-interface=SYSTEM protocol=tcp \
    dst-port=443
add chain=forward action=accept in-interface=TABLES out-interface=SYSTEM protocol=tcp \
    dst-port=443
add chain=forward action=accept in-interface=CAGE out-interface=SYSTEM protocol=tcp \
    dst-port=443
add chain=forward action=drop comment="everything else between zones"
# ===== FLOOR · step 3 · The Internet and the Fish Tank =====
/ip address add address=198.51.100.2/30 interface=wan
/ip route add dst-address=0.0.0.0/0 gateway=198.51.100.1
/ip dns set servers=198.51.100.1 allow-remote-requests=yes
/ip firewall nat add chain=srcnat out-interface=wan action=masquerade
/ip firewall address-list add list=tank-cloud address=tank.example \
    comment="the one place the tank may call"
/ip firewall filter
add chain=forward action=accept in-interface=GUEST out-interface=wan \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface=HOTEL out-interface=wan protocol=tcp \
    dst-port=80,443 place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface=THINGS out-interface=wan protocol=tcp \
    dst-port=443 \
    dst-address-list=tank-cloud place-before=[find comment="everything else between zones"]
# ===== FLOOR · step 5 · Nobody Can Write =====
/user group
add name=look policy=ssh,read,test
add name=gate policy=ssh,ftp,read,write,test,policy,sensitive
add name=glass policy=local,read,write,policy,test,reboot,password,sensitive,ftp
/user settings set minimum-password-length=16 minimum-categories=3
/user
add name=it-look group=look address=10.80.99.0/24 password="********"
add name=gate group=gate address=10.80.98.10/32 password="********"
add name=glass group=glass password="********" comment="sealed envelope, console port only"
/ip ssh set password-authentication=no
# --- wait a few seconds, then: ---
/user disable admin
# ===== FLOOR · step 6 · One Cable Between the Departments =====
/ip address add address=172.30.0.1/30 interface=eye
/ip route add dst-address=10.90.40.0/24 gateway=172.30.0.2
/ip firewall filter
add chain=forward action=accept in-interface=GATE out-interface=eye \
    src-address=10.80.98.10 dst-address=172.30.0.2 \
    protocol=tcp dst-port=22 place-before=[find comment="everything else between zones"]
add chain=input action=accept in-interface=eye src-address=172.30.0.2 protocol=icmp \
    place-before=[find comment="everything else to the router"]
# ===== FLOOR · step 7 · Two Logs, Two Owners =====
/system logging action
add name=ours target=remote remote=10.80.98.10 remote-port=514
add name=theirs target=remote remote=10.90.40.10 remote-port=514 src-address=172.30.0.1
/system logging
add topics=system action=ours prefix=FLOOR
add topics=system action=theirs prefix=FLOOR
add topics=account action=ours prefix=FLOOR
add topics=account action=theirs prefix=FLOOR
add topics=critical action=ours prefix=FLOOR
add topics=critical action=theirs prefix=FLOOR
add topics=error action=ours prefix=FLOOR
add topics=error action=theirs prefix=FLOOR
add topics=warning action=ours prefix=FLOOR
add topics=warning action=theirs prefix=FLOOR
add topics=script action=ours prefix=FLOOR
add topics=script action=theirs prefix=FLOOR
/ip firewall filter add chain=forward action=accept in-interface=eye out-interface=GATE \
    src-address=172.30.0.2 \
    dst-address=10.80.98.10 protocol=udp dst-port=514 \
    comment="surveillance's log, one way" \
    place-before=[find comment="everything else between zones"]
# ===== FLOOR · step 8 · Noticing What Didn't Come Through the Gate =====
/system script
add name=print policy=read,write,policy,test,sensitive,ftp source={
  # one number for the whole configuration; the header line with the date is left out
  :global now
  :local f ("now-" . [:rndstr length=8 from="abcdefghijkmnpqrstuvwxyz"])
  /export file=$f
  :delay 2s
  :local t [/file get "$f.rsc" contents]
  /file remove "$f.rsc"
  # RouterOS lists this section or leaves it out, depending on when it was last asked: not
  # a change
  :local k [:find $t "\n/system keymat-provider"]
  :if ([:typeof $k] = "num") do={
    :local e [:find $t "\n/" ($k + 1)]
    :if ([:typeof $e] != "num") do={ :set e ([:len $t] - 1) }
    :set t ([:pick $t 0 $k] . [:pick $t $e [:len $t]])
  }
  :set now [:convert [:pick $t [:find $t "\n"] [:len $t]] transform=md5 to=hex]
}
add name=approve policy=read,write,policy,test,sensitive,ftp source={
  :global now; :global approved
  /system script run print
  :set approved $now
  :log warning ("approved configuration is " . $approved)
}
add name=watch policy=read,write,policy,test,sensitive,ftp source={
  :global now; :global approved
  :do { /system script run print } on-error={ :set now "unreadable" }
  :if ([:typeof $approved] = "nothing") do={
    :log error "NO APPROVED CONFIGURATION: this router was restarted"
  } else={
    :if ($now != $approved) do={ :log error ("CHANGED OUTSIDE THE GATE: " . $now . \
    " is not " . $approved) }
  }
}
/system scheduler add name=watch interval=2m on-event="/system script run watch" \
    policy=read,write,policy,test,sensitive,ftp
# ===== EYE · step 1 · Two Departments, Two Routers =====
/system identity set name=EYE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface vlan
add name=CAMS vlan-id=10 interface=cams comment="cameras"
add name=RECORD vlan-id=20 interface=cams comment="recorders"
add name=WATCH vlan-id=30 interface=cams comment="the monitor room"
add name=ELOG vlan-id=40 interface=cams comment="surveillance log host"
/ip address
add address=10.90.10.1/24 interface=CAMS
add address=10.90.20.1/24 interface=RECORD
add address=10.90.30.1/24 interface=WATCH
add address=10.90.40.1/24 interface=ELOG
# ===== EYE · step 4 · Cameras Never Call =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 in-interface=WATCH \
    comment="surveillance may look"
add chain=input action=accept protocol=icmp in-interface=WATCH
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=RECORD out-interface=CAMS protocol=tcp \
    dst-port=554 comment="recorders fetch, cameras never call"
add chain=forward action=accept in-interface=WATCH out-interface=RECORD protocol=tcp \
    dst-port=8443
add chain=forward action=drop comment="everything else between zones"
# ===== EYE · step 5 · Nobody Can Write =====
/user group
add name=look policy=ssh,read,test
add name=gate policy=ssh,ftp,read,write,test,policy,sensitive
add name=glass policy=local,read,write,policy,test,reboot,password,sensitive,ftp
/user settings set minimum-password-length=16 minimum-categories=3
/user
add name=watch-look group=look address=10.90.30.0/24 password="********"
add name=gate group=gate address=172.30.0.1/32,10.80.98.10/32 password="********"
add name=glass group=glass password="********" comment="sealed envelope, console port only"
/ip ssh set password-authentication=no
# --- wait a few seconds, then: ---
/user disable admin
# ===== EYE · step 6 · One Cable Between the Departments =====
/ip address add address=172.30.0.2/30 interface=floor
/ip route add dst-address=10.80.98.0/24 gateway=172.30.0.1
/ip firewall filter
add chain=input action=accept in-interface=floor src-address=10.80.98.10 protocol=tcp \
    dst-port=22 \
    comment="the gate may write" place-before=[find comment="everything else to the router"]
add chain=forward action=accept in-interface=floor out-interface=ELOG \
    src-address=172.30.0.1 dst-address=10.90.40.10 \
    protocol=udp dst-port=514 comment="the floor's log, one way" \
    place-before=[find comment="everything else between zones"]
# ===== EYE · step 7 · Two Logs, Two Owners =====
/system logging action
add name=ours target=remote remote=10.90.40.10 remote-port=514
add name=theirs target=remote remote=10.80.98.10 remote-port=514 src-address=172.30.0.2
/system logging
add topics=system action=ours prefix=EYE
add topics=system action=theirs prefix=EYE
add topics=account action=ours prefix=EYE
add topics=account action=theirs prefix=EYE
add topics=critical action=ours prefix=EYE
add topics=critical action=theirs prefix=EYE
add topics=error action=ours prefix=EYE
add topics=error action=theirs prefix=EYE
add topics=warning action=ours prefix=EYE
add topics=warning action=theirs prefix=EYE
add topics=script action=ours prefix=EYE
add topics=script action=theirs prefix=EYE
# ===== EYE · step 8 · Noticing What Didn't Come Through the Gate =====
/system script
add name=print policy=read,write,policy,test,sensitive,ftp source={
  # one number for the whole configuration; the header line with the date is left out
  :global now
  :local f ("now-" . [:rndstr length=8 from="abcdefghijkmnpqrstuvwxyz"])
  /export file=$f
  :delay 2s
  :local t [/file get "$f.rsc" contents]
  /file remove "$f.rsc"
  # RouterOS lists this section or leaves it out, depending on when it was last asked: not
  # a change
  :local k [:find $t "\n/system keymat-provider"]
  :if ([:typeof $k] = "num") do={
    :local e [:find $t "\n/" ($k + 1)]
    :if ([:typeof $e] != "num") do={ :set e ([:len $t] - 1) }
    :set t ([:pick $t 0 $k] . [:pick $t $e [:len $t]])
  }
  :set now [:convert [:pick $t [:find $t "\n"] [:len $t]] transform=md5 to=hex]
}
add name=approve policy=read,write,policy,test,sensitive,ftp source={
  :global now; :global approved
  /system script run print
  :set approved $now
  :log warning ("approved configuration is " . $approved)
}
add name=watch policy=read,write,policy,test,sensitive,ftp source={
  :global now; :global approved
  :do { /system script run print } on-error={ :set now "unreadable" }
  :if ([:typeof $approved] = "nothing") do={
    :log error "NO APPROVED CONFIGURATION: this router was restarted"
  } else={
    :if ($now != $approved) do={ :log error ("CHANGED OUTSIDE THE GATE: " . $now . \
    " is not " . $approved) }
  }
}
/system scheduler add name=watch interval=2m on-event="/system script run watch" \
    policy=read,write,policy,test,sensitive,ftp
