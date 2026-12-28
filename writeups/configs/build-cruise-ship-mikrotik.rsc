# Build: The Cruise Ship Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-cruise-ship.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== CORE-FWD · step 1 · Nine Networks, Twice =====
/system identity set name=CORE-FWD
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.90.99.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=ship protocol-mode=none \
    comment="without it a virtual router never hears its shared address"
/interface bridge port add bridge=ship interface=lan
/interface vlan
add name=GUESTS vlan-id=10 interface=ship comment="phones and televisions"
add name=CREW vlan-id=20 interface=ship comment="crew phones"
add name=TILLS vlan-id=30 interface=ship comment="bars and shops"
add name=MUSTER vlan-id=40 interface=ship comment="lifeboat station tablets"
add name=CAMS vlan-id=50 interface=ship comment="cameras"
add name=SERVERS vlan-id=60 interface=ship comment="accounts, muster list, recorder"
add name=BRIDGE vlan-id=70 interface=ship comment="the bridge router, and nothing else"
add name=IT vlan-id=99 interface=ship comment="the ship's IT office"
/ip address
add address=10.100.0.2/19 interface=GUESTS
add address=10.90.20.2/24 interface=CREW
add address=10.90.30.2/24 interface=TILLS
add address=10.90.40.2/24 interface=MUSTER
add address=10.90.50.2/24 interface=CAMS
add address=10.90.60.2/24 interface=SERVERS
add address=10.90.70.2/24 interface=BRIDGE
add address=10.90.99.2/24 interface=IT
# ===== CORE-FWD · step 2 · One Gateway out of Two =====
/interface vrrp
add name=vr-GUESTS interface=GUESTS vrid=10 version=3 priority=100
add name=vr-CREW interface=CREW vrid=20 version=3 priority=100
add name=vr-TILLS interface=TILLS vrid=30 version=3 priority=100
add name=vr-MUSTER interface=MUSTER vrid=40 version=3 priority=100
add name=vr-CAMS interface=CAMS vrid=50 version=3 priority=100
add name=vr-SERVERS interface=SERVERS vrid=60 version=3 priority=100
add name=vr-BRIDGE interface=BRIDGE vrid=70 version=3 priority=100
add name=vr-IT interface=IT vrid=99 version=3 priority=100
/ip address
add address=10.100.0.1/32 interface=vr-GUESTS
add address=10.90.20.1/32 interface=vr-CREW
add address=10.90.30.1/32 interface=vr-TILLS
add address=10.90.40.1/32 interface=vr-MUSTER
add address=10.90.50.1/32 interface=vr-CAMS
add address=10.90.60.1/32 interface=vr-SERVERS
add address=10.90.70.1/32 interface=vr-BRIDGE
add address=10.90.99.1/32 interface=vr-IT
/interface list
add name=guests
add name=crew
add name=tills
add name=muster
add name=cams
add name=servers
add name=bridge
add name=it
/interface list member
add list=guests interface=GUESTS
add list=guests interface=vr-GUESTS
add list=crew interface=CREW
add list=crew interface=vr-CREW
add list=tills interface=TILLS
add list=tills interface=vr-TILLS
add list=muster interface=MUSTER
add list=muster interface=vr-MUSTER
add list=cams interface=CAMS
add list=cams interface=vr-CAMS
add list=servers interface=SERVERS
add list=servers interface=vr-SERVERS
add list=bridge interface=BRIDGE
add list=bridge interface=vr-BRIDGE
add list=it interface=IT
add list=it interface=vr-IT
/ip pool
add name=guests ranges=10.100.1.0-10.100.15.255
add name=crew ranges=10.90.20.100-10.90.20.170
/ip dhcp-server
add name=guests interface=GUESTS address-pool=guests lease-time=2h
add name=crew interface=CREW address-pool=crew lease-time=1d
/ip dhcp-server network
add address=10.100.0.0/19 gateway=10.100.0.1 dns-server=10.100.0.1
add address=10.90.20.0/24 gateway=10.90.20.1 dns-server=10.90.20.1
# ===== CORE-FWD · step 3 · Who May Talk to Whom =====
/ip firewall address-list
add list=other-core address=10.100.0.3
add list=other-core address=10.90.20.3
add list=other-core address=10.90.30.3
add list=other-core address=10.90.40.3
add list=other-core address=10.90.50.3
add list=other-core address=10.90.60.3
add list=other-core address=10.90.70.3
add list=other-core address=10.90.99.3
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp src-address-list=other-core
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=it
add chain=input action=accept protocol=icmp in-interface-list=it
add chain=input action=accept protocol=udp dst-port=53,67 in-interface-list=guests
add chain=input action=accept protocol=udp dst-port=53,67 in-interface-list=crew
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=tills dst-address=10.90.60.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=muster dst-address=10.90.60.10 \
    protocol=tcp dst-port=8443
add chain=forward action=accept in-interface-list=cams dst-address=10.90.60.10 \
    protocol=tcp dst-port=554
add chain=forward action=drop comment="everything else between zones"
# ===== CORE-FWD · step 4 · Four Ways off the Ship =====
/interface list add name=INTERNET
/interface list member
add list=INTERNET interface=port
add list=INTERNET interface=leo
/ip route
add comment="probe port" dst-address=1.1.1.1/32 gateway=port scope=10 disabled=yes
add comment=port dst-address=0.0.0.0/0 gateway=1.1.1.1 distance=1 target-scope=11 \
    check-gateway=ping
add comment="probe leo" dst-address=8.8.8.8/32 gateway=leo scope=10 disabled=yes
add comment=leo dst-address=0.0.0.0/0 gateway=8.8.8.8 distance=3 target-scope=11 \
    check-gateway=ping
/ip dhcp-client
add interface=port add-default-route=no use-peer-dns=no use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="probe port"] disabled=no gateway=($"gateway-address" . \
    "%port")
  }
}
add interface=leo add-default-route=no use-peer-dns=no use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="probe leo"] disabled=no gateway=($"gateway-address" . \
    "%leo")
  }
}
/ip route
add dst-address=10.0.0.0/8 blackhole distance=250 \
    comment="what has no road inside doesn't try the internet"
add dst-address=172.16.0.0/12 blackhole distance=250
add dst-address=192.168.0.0/16 blackhole distance=250
/ip dns set servers=149.112.112.112,1.0.0.1 allow-remote-requests=yes
/ip firewall nat add chain=srcnat out-interface-list=INTERNET action=masquerade
/ip firewall filter
add chain=forward action=accept in-interface-list=guests out-interface-list=INTERNET \
    comment="guests online" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface-list=crew out-interface-list=INTERNET \
    comment="crew online" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-FWD · step 5 · The Lookout =====
/system script add name=lookout policy=read,write,policy,test source={
  :global good
  :if ([:typeof $good] = "nothing") do={ :set good 0 }
  :local now [/interface vrrp get vr-SERVERS priority]
  :local p 100
  :if ([:len [/ip route find comment=leo active]] > 0) do={ :set p 120 }
  :if ([:len [/ip route find comment=port active]] > 0) do={ :set p 140 }
  # worse: at once. better: only after it has stayed better for 30 seconds, and only to
  # get the lead. A new number restarts VRRP, and for 8 seconds there may be no gateway
  :if ($p > $now) do={ :set good ($good + 1) } else={ :set good 0 }
  :if (($p < $now) or (($good >= 3) and ![/interface vrrp get vr-SERVERS master])) do={
    /interface vrrp set [find] priority=$p
    :set good 0
    :log warning ("lookout: priority " . $now . " is now " . $p)
  }
}
/system scheduler add name=lookout interval=10s on-event="/system script run lookout" \
    policy=read,write,policy,test
# ===== CORE-FWD · step 6 · One Ship, One Key =====
/interface wireguard add name=shore private-key="<ship-private>" listen-port=51820 \
    mtu=1420 disabled=yes
/ip address add address=10.90.254.1/30 interface=shore
/ip route add dst-address=10.1.0.0/16 gateway=shore
/ip route add dst-address=10.91.0.0/16 gateway=10.90.70.10
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=shore public-key="<office-pub>" \
    endpoint-address=192.0.2.2 endpoint-port=51820 \
    allowed-address=10.1.0.0/16,10.90.254.2/32 \
    persistent-keepalive=10s
/interface vrrp set vr-SERVERS on-master="/interface wireguard enable shore" \
    on-backup="/interface wireguard disable shore"
/interface wireguard set shore disabled=(![/interface vrrp get vr-SERVERS master])
/ip firewall filter
add chain=forward action=accept src-address=10.90.60.10 dst-address=10.1.10.0/24 \
    in-interface-list=servers \
    out-interface=shore protocol=tcp dst-port=443 \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept src-address=10.1.10.0/24 dst-address=10.90.60.10 \
    in-interface=shore \
    protocol=tcp dst-port=443 place-before=[find comment="everything else between zones"]
/tool netwatch add host=10.90.254.2 interval=10s \
    comment="is the office still there? no answer: WireGuard makes a new key"
/system ntp client set enabled=yes servers=192.0.2.1,10.90.60.3
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=10
/ip firewall filter add chain=input action=accept protocol=udp dst-port=123 \
    src-address=10.90.60.3 \
    place-before=[find comment="everything else to the router"]
# ===== CORE-FWD · step 7 · The Bridge =====
/ip firewall filter
add chain=forward action=accept src-address=10.91.10.0/24 dst-address=10.90.60.10 \
    in-interface-list=bridge \
    protocol=udp dst-port=10110 comment="the position, one way" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept src-address=10.91.20.20 dst-address=10.90.60.10 \
    in-interface-list=bridge \
    protocol=tcp dst-port=443 comment="charts" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-FWD · step 8 · The Engine Maker's Door =====
/ip firewall filter add chain=forward action=accept src-address=10.1.30.20 \
    dst-address=10.91.30.20 in-interface=shore \
    out-interface-list=bridge protocol=tcp dst-port=502 \
    comment="the engine maker, as far as the bridge's door" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-FWD · step 9 · Everybody's Share =====
/ip firewall mangle
add chain=output action=mark-packet new-packet-mark=ship passthrough=no \
    out-interface-list=INTERNET \
    protocol=udp dst-port=51820
add chain=forward action=mark-packet new-packet-mark=ship passthrough=no in-interface=shore
add chain=forward action=mark-packet new-packet-mark=crew-up passthrough=no \
    in-interface-list=crew \
    out-interface-list=INTERNET
add chain=forward action=mark-packet new-packet-mark=guests-up passthrough=no \
    in-interface-list=guests \
    out-interface-list=INTERNET
add chain=forward action=mark-packet new-packet-mark=crew-down passthrough=no \
    in-interface-list=INTERNET \
    out-interface-list=crew
add chain=forward action=mark-packet new-packet-mark=guests-down passthrough=no \
    in-interface-list=INTERNET \
    out-interface-list=guests
/queue type
add name=fair-up kind=pcq pcq-classifier=src-address
add name=fair-down kind=pcq pcq-classifier=dst-address
/queue tree
add name=down parent=lan max-limit=9M
add name=down-ship parent=down packet-mark=ship priority=1 limit-at=1M max-limit=900M
add name=down-crew parent=down packet-mark=crew-down priority=5 queue=fair-down
add name=down-guests parent=down packet-mark=guests-down priority=8 queue=fair-down
add name=up-port parent=port max-limit=900M
add name=up-port-ship parent=up-port packet-mark=ship priority=1 limit-at=1M max-limit=900M
add name=up-port-crew parent=up-port packet-mark=crew-up priority=5 queue=fair-up
add name=up-port-guests parent=up-port packet-mark=guests-up priority=8 queue=fair-up
add name=up-leo parent=leo max-limit=18M
add name=up-leo-ship parent=up-leo packet-mark=ship priority=1 limit-at=1M max-limit=18M
add name=up-leo-crew parent=up-leo packet-mark=crew-up priority=5 queue=fair-up
add name=up-leo-guests parent=up-leo packet-mark=guests-up priority=8 queue=fair-up
/system script add name=share policy=read,write,policy,test source={
  # the line we divide is as wide as the carrier behind it
  :if (([:len [/ip route find comment=port active]] > 0) and \
    ([/queue tree get down max-limit] != 900000000)) do={ /queue tree set down \
    max-limit=900M }
  :if (([:len [/ip route find comment=leo active]] > 0) and \
    ([/queue tree get down max-limit] != 150000000)) do={ /queue tree set down \
    max-limit=150M }
}
/system scheduler add name=share interval=10s on-event="/system script run share" \
    policy=read,write,policy,test
# ===== CORE-AFT · step 1 · Nine Networks, Twice =====
/system identity set name=CORE-AFT
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.90.99.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=ship protocol-mode=none \
    comment="without it a virtual router never hears its shared address"
/interface bridge port add bridge=ship interface=lan
/interface vlan
add name=GUESTS vlan-id=10 interface=ship comment="phones and televisions"
add name=CREW vlan-id=20 interface=ship comment="crew phones"
add name=TILLS vlan-id=30 interface=ship comment="bars and shops"
add name=MUSTER vlan-id=40 interface=ship comment="lifeboat station tablets"
add name=CAMS vlan-id=50 interface=ship comment="cameras"
add name=SERVERS vlan-id=60 interface=ship comment="accounts, muster list, recorder"
add name=BRIDGE vlan-id=70 interface=ship comment="the bridge router, and nothing else"
add name=IT vlan-id=99 interface=ship comment="the ship's IT office"
/ip address
add address=10.100.0.3/19 interface=GUESTS
add address=10.90.20.3/24 interface=CREW
add address=10.90.30.3/24 interface=TILLS
add address=10.90.40.3/24 interface=MUSTER
add address=10.90.50.3/24 interface=CAMS
add address=10.90.60.3/24 interface=SERVERS
add address=10.90.70.3/24 interface=BRIDGE
add address=10.90.99.3/24 interface=IT
# ===== CORE-AFT · step 2 · One Gateway out of Two =====
/interface vrrp
add name=vr-GUESTS interface=GUESTS vrid=10 version=3 priority=100
add name=vr-CREW interface=CREW vrid=20 version=3 priority=100
add name=vr-TILLS interface=TILLS vrid=30 version=3 priority=100
add name=vr-MUSTER interface=MUSTER vrid=40 version=3 priority=100
add name=vr-CAMS interface=CAMS vrid=50 version=3 priority=100
add name=vr-SERVERS interface=SERVERS vrid=60 version=3 priority=100
add name=vr-BRIDGE interface=BRIDGE vrid=70 version=3 priority=100
add name=vr-IT interface=IT vrid=99 version=3 priority=100
/ip address
add address=10.100.0.1/32 interface=vr-GUESTS
add address=10.90.20.1/32 interface=vr-CREW
add address=10.90.30.1/32 interface=vr-TILLS
add address=10.90.40.1/32 interface=vr-MUSTER
add address=10.90.50.1/32 interface=vr-CAMS
add address=10.90.60.1/32 interface=vr-SERVERS
add address=10.90.70.1/32 interface=vr-BRIDGE
add address=10.90.99.1/32 interface=vr-IT
/interface list
add name=guests
add name=crew
add name=tills
add name=muster
add name=cams
add name=servers
add name=bridge
add name=it
/interface list member
add list=guests interface=GUESTS
add list=guests interface=vr-GUESTS
add list=crew interface=CREW
add list=crew interface=vr-CREW
add list=tills interface=TILLS
add list=tills interface=vr-TILLS
add list=muster interface=MUSTER
add list=muster interface=vr-MUSTER
add list=cams interface=CAMS
add list=cams interface=vr-CAMS
add list=servers interface=SERVERS
add list=servers interface=vr-SERVERS
add list=bridge interface=BRIDGE
add list=bridge interface=vr-BRIDGE
add list=it interface=IT
add list=it interface=vr-IT
/ip pool
add name=guests ranges=10.100.16.0-10.100.31.250
add name=crew ranges=10.90.20.171-10.90.20.250
/ip dhcp-server
add name=guests interface=GUESTS address-pool=guests lease-time=2h
add name=crew interface=CREW address-pool=crew lease-time=1d
/ip dhcp-server network
add address=10.100.0.0/19 gateway=10.100.0.1 dns-server=10.100.0.1
add address=10.90.20.0/24 gateway=10.90.20.1 dns-server=10.90.20.1
# ===== CORE-AFT · step 3 · Who May Talk to Whom =====
/ip firewall address-list
add list=other-core address=10.100.0.2
add list=other-core address=10.90.20.2
add list=other-core address=10.90.30.2
add list=other-core address=10.90.40.2
add list=other-core address=10.90.50.2
add list=other-core address=10.90.60.2
add list=other-core address=10.90.70.2
add list=other-core address=10.90.99.2
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp src-address-list=other-core
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=it
add chain=input action=accept protocol=icmp in-interface-list=it
add chain=input action=accept protocol=udp dst-port=53,67 in-interface-list=guests
add chain=input action=accept protocol=udp dst-port=53,67 in-interface-list=crew
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=tills dst-address=10.90.60.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=muster dst-address=10.90.60.10 \
    protocol=tcp dst-port=8443
add chain=forward action=accept in-interface-list=cams dst-address=10.90.60.10 \
    protocol=tcp dst-port=554
add chain=forward action=drop comment="everything else between zones"
# ===== CORE-AFT · step 4 · Four Ways off the Ship =====
/interface list add name=INTERNET
/interface list member
add list=INTERNET interface=cell
add list=INTERNET interface=geo
/ip route
add comment="probe cell" dst-address=9.9.9.9/32 gateway=cell scope=10 disabled=yes
add comment=cell dst-address=0.0.0.0/0 gateway=9.9.9.9 distance=2 target-scope=11 \
    check-gateway=ping
add comment="probe geo" dst-address=208.67.222.222/32 gateway=geo scope=10 disabled=yes
add comment=geo dst-address=0.0.0.0/0 gateway=208.67.222.222 distance=4 target-scope=11 \
    check-gateway=ping
/ip dhcp-client
add interface=cell add-default-route=no use-peer-dns=no use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="probe cell"] disabled=no gateway=($"gateway-address" . \
    "%cell")
  }
}
add interface=geo add-default-route=no use-peer-dns=no use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="probe geo"] disabled=no gateway=($"gateway-address" . \
    "%geo")
  }
}
/ip route
add dst-address=10.0.0.0/8 blackhole distance=250 \
    comment="what has no road inside doesn't try the internet"
add dst-address=172.16.0.0/12 blackhole distance=250
add dst-address=192.168.0.0/16 blackhole distance=250
/ip dns set servers=149.112.112.112,1.0.0.1 allow-remote-requests=yes
/ip firewall nat add chain=srcnat out-interface-list=INTERNET action=masquerade
/ip firewall filter
add chain=forward action=accept in-interface-list=guests out-interface-list=INTERNET \
    comment="guests online" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface-list=crew out-interface-list=INTERNET \
    comment="crew online" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-AFT · step 5 · The Lookout =====
/system script add name=lookout policy=read,write,policy,test source={
  :global good
  :if ([:typeof $good] = "nothing") do={ :set good 0 }
  :local now [/interface vrrp get vr-SERVERS priority]
  :local p 100
  :if ([:len [/ip route find comment=geo active]] > 0) do={ :set p 110 }
  :if ([:len [/ip route find comment=cell active]] > 0) do={ :set p 130 }
  # worse: at once. better: only after it has stayed better for 30 seconds, and only to
  # get the lead. A new number restarts VRRP, and for 8 seconds there may be no gateway
  :if ($p > $now) do={ :set good ($good + 1) } else={ :set good 0 }
  :if (($p < $now) or (($good >= 3) and ![/interface vrrp get vr-SERVERS master])) do={
    /interface vrrp set [find] priority=$p
    :set good 0
    :log warning ("lookout: priority " . $now . " is now " . $p)
  }
}
/system scheduler add name=lookout interval=10s on-event="/system script run lookout" \
    policy=read,write,policy,test
# ===== CORE-AFT · step 6 · One Ship, One Key =====
/interface wireguard add name=shore private-key="<ship-private>" listen-port=51820 \
    mtu=1420 disabled=yes
/ip address add address=10.90.254.1/30 interface=shore
/ip route add dst-address=10.1.0.0/16 gateway=shore
/ip route add dst-address=10.91.0.0/16 gateway=10.90.70.10
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=shore public-key="<office-pub>" \
    endpoint-address=192.0.2.2 endpoint-port=51820 \
    allowed-address=10.1.0.0/16,10.90.254.2/32 \
    persistent-keepalive=10s
/interface vrrp set vr-SERVERS on-master="/interface wireguard enable shore" \
    on-backup="/interface wireguard disable shore"
/interface wireguard set shore disabled=(![/interface vrrp get vr-SERVERS master])
/ip firewall filter
add chain=forward action=accept src-address=10.90.60.10 dst-address=10.1.10.0/24 \
    in-interface-list=servers \
    out-interface=shore protocol=tcp dst-port=443 \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept src-address=10.1.10.0/24 dst-address=10.90.60.10 \
    in-interface=shore \
    protocol=tcp dst-port=443 place-before=[find comment="everything else between zones"]
/tool netwatch add host=10.90.254.2 interval=10s \
    comment="is the office still there? no answer: WireGuard makes a new key"
/system ntp client set enabled=yes servers=192.0.2.1,10.90.60.2
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=10
/ip firewall filter add chain=input action=accept protocol=udp dst-port=123 \
    src-address=10.90.60.2 \
    place-before=[find comment="everything else to the router"]
# ===== CORE-AFT · step 7 · The Bridge =====
/ip firewall filter
add chain=forward action=accept src-address=10.91.10.0/24 dst-address=10.90.60.10 \
    in-interface-list=bridge \
    protocol=udp dst-port=10110 comment="the position, one way" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept src-address=10.91.20.20 dst-address=10.90.60.10 \
    in-interface-list=bridge \
    protocol=tcp dst-port=443 comment="charts" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-AFT · step 8 · The Engine Maker's Door =====
/ip firewall filter add chain=forward action=accept src-address=10.1.30.20 \
    dst-address=10.91.30.20 in-interface=shore \
    out-interface-list=bridge protocol=tcp dst-port=502 \
    comment="the engine maker, as far as the bridge's door" \
    place-before=[find comment="everything else between zones"]
# ===== CORE-AFT · step 9 · Everybody's Share =====
/ip firewall mangle
add chain=output action=mark-packet new-packet-mark=ship passthrough=no \
    out-interface-list=INTERNET \
    protocol=udp dst-port=51820
add chain=forward action=mark-packet new-packet-mark=ship passthrough=no in-interface=shore
add chain=forward action=mark-packet new-packet-mark=crew-up passthrough=no \
    in-interface-list=crew \
    out-interface-list=INTERNET
add chain=forward action=mark-packet new-packet-mark=guests-up passthrough=no \
    in-interface-list=guests \
    out-interface-list=INTERNET
add chain=forward action=mark-packet new-packet-mark=crew-down passthrough=no \
    in-interface-list=INTERNET \
    out-interface-list=crew
add chain=forward action=mark-packet new-packet-mark=guests-down passthrough=no \
    in-interface-list=INTERNET \
    out-interface-list=guests
/queue type
add name=fair-up kind=pcq pcq-classifier=src-address
add name=fair-down kind=pcq pcq-classifier=dst-address
/queue tree
add name=down parent=lan max-limit=9M
add name=down-ship parent=down packet-mark=ship priority=1 limit-at=1M max-limit=900M
add name=down-crew parent=down packet-mark=crew-down priority=5 queue=fair-down
add name=down-guests parent=down packet-mark=guests-down priority=8 queue=fair-down
add name=up-cell parent=cell max-limit=18M
add name=up-cell-ship parent=up-cell packet-mark=ship priority=1 limit-at=1M max-limit=18M
add name=up-cell-crew parent=up-cell packet-mark=crew-up priority=5 queue=fair-up
add name=up-cell-guests parent=up-cell packet-mark=guests-up priority=8 queue=fair-up
add name=up-geo parent=geo max-limit=1800k
add name=up-geo-ship parent=up-geo packet-mark=ship priority=1 limit-at=1M max-limit=1800k
add name=up-geo-crew parent=up-geo packet-mark=crew-up priority=5 queue=fair-up
add name=up-geo-guests parent=up-geo packet-mark=guests-up priority=8 queue=fair-up
/system script add name=share policy=read,write,policy,test source={
  # the line we divide is as wide as the carrier behind it
  :if (([:len [/ip route find comment=cell active]] > 0) and \
    ([/queue tree get down max-limit] != 80000000)) do={ /queue tree set down \
    max-limit=80M }
  :if (([:len [/ip route find comment=geo active]] > 0) and \
    ([/queue tree get down max-limit] != 9000000)) do={ /queue tree set down max-limit=9M }
}
/system scheduler add name=share interval=10s on-event="/system script run share" \
    policy=read,write,policy,test
/ip firewall filter
add chain=forward action=reject reject-with=icmp-admin-prohibited in-interface-list=guests \
    out-interface=geo \
    comment="the slow satellite is not for guests" \
    place-before=[find comment="guests online"]
/queue tree set up-geo-crew max-limit=512k
# ===== BRIDGE · step 7 · The Bridge =====
/system identity set name=BRIDGE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.91.20.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface vlan
add name=SHIP vlan-id=70 interface=ship comment="the only cable to the ship's network"
add name=SENSORS vlan-id=10 interface=inner comment="position, speed, depth"
add name=HELM vlan-id=20 interface=inner comment="charts and consoles"
add name=ENGINE vlan-id=30 interface=inner comment="engine controllers"
/ip address
add address=10.90.70.10/24 interface=SHIP
add address=10.91.10.1/24 interface=SENSORS
add address=10.91.20.1/24 interface=HELM
add address=10.91.30.1/24 interface=ENGINE
/ip route add dst-address=10.90.60.10/32 gateway=10.90.70.1 \
    comment="the ship's server. There is no default route"
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 in-interface=HELM \
    src-address=10.91.20.20
add chain=input action=drop
add chain=forward action=drop out-interface=SENSORS \
    comment="nothing goes to the sensors, not even an answer"
add chain=forward action=accept in-interface=SENSORS out-interface=SHIP \
    dst-address=10.90.60.10 protocol=udp \
    dst-port=10110
add chain=forward action=accept in-interface=SENSORS out-interface=HELM protocol=udp \
    dst-port=10110
add chain=forward action=drop in-interface=SENSORS
add chain=forward action=drop in-interface=ENGINE out-interface=SHIP \
    comment="engine to ship: no"
add chain=forward action=drop in-interface=SHIP out-interface=ENGINE \
    comment="ship to engine: no"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=HELM out-interface=SHIP \
    dst-address=10.90.60.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface=HELM out-interface=ENGINE protocol=tcp \
    dst-port=502
add chain=forward action=drop log=yes log-prefix="BRIDGE"
# ===== BRIDGE · step 8 · The Engine Maker's Door =====
/ip route add dst-address=10.1.30.20/32 gateway=10.90.70.1 comment="the engine maker"
/ip firewall filter
add chain=forward action=accept in-interface=SHIP out-interface=ENGINE \
    src-address-list=door \
    dst-address=10.91.30.20 protocol=tcp dst-port=502 \
    place-before=[find comment="engine to ship: no"]
add chain=forward action=accept in-interface=ENGINE out-interface=SHIP \
    dst-address-list=door \
    protocol=tcp src-port=502 connection-state=established \
    place-before=[find comment="engine to ship: no"]
/system script
add name=open-door policy=read,write,test source={
  /ip firewall address-list remove [find list=door]
  /ip firewall address-list add list=door address=10.1.30.20 timeout=2h
  :log warning "the door to the engine is open for 2 hours"
}
add name=shut-door policy=read,write,test source={
  /ip firewall address-list remove [find list=door]
  :log warning "the door to the engine is shut"
}
# ===== OFFICE · step 1 · Nine Networks, Twice =====
/system identity set name=OFFICE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.1.10.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface vlan
add name=DESKS vlan-id=10 interface=lan
add name=MAKERS vlan-id=30 interface=lan comment="outside engineers land here"
/ip address
add address=192.0.2.2/30 interface=wan
add address=10.1.10.1/24 interface=DESKS
add address=10.1.30.1/24 interface=MAKERS
/ip route add dst-address=0.0.0.0/0 gateway=192.0.2.1
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 in-interface=DESKS
add chain=input action=accept protocol=udp dst-port=51820 in-interface=wan
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop comment="everything else"
# ===== OFFICE · step 6 · One Ship, One Key =====
/interface wireguard add name=ship listen-port=51820 mtu=1420
/ip address add address=10.90.254.2/30 interface=ship
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=ship public-key="<ship-pub>" \
    allowed-address=10.90.0.0/16,10.91.30.20/32 \
    comment="no address here: the ship calls, wherever it is"
/ip route add dst-address=10.90.0.0/16 gateway=ship
/ip firewall filter
add chain=input action=accept protocol=icmp in-interface=ship \
    comment="is the office there?" \
    place-before=[find chain=input action=drop]
add chain=forward action=accept in-interface=DESKS out-interface=ship \
    dst-address=10.90.60.10 \
    protocol=tcp dst-port=443 place-before=[find comment="everything else"]
add chain=forward action=accept in-interface=ship out-interface=DESKS \
    src-address=10.90.60.10 \
    protocol=tcp dst-port=443 place-before=[find comment="everything else"]
# ===== OFFICE · step 8 · The Engine Maker's Door =====
/ip route add dst-address=10.91.30.20/32 gateway=ship
/ip firewall filter add chain=forward action=accept in-interface=MAKERS out-interface=ship \
    dst-address=10.91.30.20 \
    protocol=tcp dst-port=502 place-before=[find comment="everything else"]
