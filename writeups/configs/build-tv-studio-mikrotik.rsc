# Build: The TV Studio Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-tv-studio.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== AMBER · step 1 · Two Switches That Never Meet =====
/system identity set name=AMBER
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.23.10.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=media protocol-mode=none \
    comment="one switch, no loops possible, no spanning tree"
/interface bridge port
add bridge=media interface=sfp28-1 comment="camera 1, studio 1"
add bridge=media interface=sfp28-2 comment="camera 2, studio 1"
add bridge=media interface=sfp28-3 comment="camera 3, studio 1"
add bridge=media interface=sfp28-4 comment="camera 4, studio 2"
add bridge=media interface=sfp28-5 comment="camera 5, studio 2"
add bridge=media interface=sfp28-6 comment="camera 6, studio 2"
add bridge=media interface=sfp28-7 comment="graphics"
add bridge=media interface=sfp28-8 comment="playout 1"
add bridge=media interface=sfp28-9 comment="playout 2"
add bridge=media interface=sfp28-10 comment="master control"
add bridge=media interface=sfp28-11 comment="gateway"
add bridge=media interface=sfp28-12 comment="encoder to the transmitter"
add bridge=media interface=sfp28-13 comment="clock"
add bridge=media interface=qsfp28-1-1 comment="vision mixer"
add bridge=media interface=qsfp28-2-1 comment="multiviewer"
/ip address add address=10.23.10.11/24 interface=ether1 \
    comment="for the engineers. The media side has no address"
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 in-interface=ether1 \
    src-address=10.23.10.0/24
add chain=input action=drop
/system ntp client set enabled=yes servers=10.23.10.1
/interface ethernet set [find name~"sfp28-1[4-6]"] disabled=yes comment="spare: dark"
# ===== AMBER · step 2 · Ask, and Only Then Get =====
/interface bridge set media igmp-snooping=yes igmp-version=3 multicast-querier=yes
/interface bridge port set [find bridge=media] fast-leave=yes multicast-router=disabled \
    unknown-multicast-flood=no
# ===== AMBER · step 3 · One Port, One Voice =====
# for a router that forwards in software, like my lab. A CRS518 never looks at these lines:
# its switch chip needs the rules from step 3 of the post
/interface bridge filter
add chain=forward action=accept in-interface=sfp28-1 mac-protocol=ip \
    dst-address=239.10.1.0/24 ip-protocol=udp comment="camera 1, studio 1"
add chain=forward action=accept in-interface=sfp28-2 mac-protocol=ip \
    dst-address=239.10.2.0/24 ip-protocol=udp comment="camera 2, studio 1"
add chain=forward action=accept in-interface=sfp28-3 mac-protocol=ip \
    dst-address=239.10.3.0/24 ip-protocol=udp comment="camera 3, studio 1"
add chain=forward action=accept in-interface=sfp28-4 mac-protocol=ip \
    dst-address=239.10.4.0/24 ip-protocol=udp comment="camera 4, studio 2"
add chain=forward action=accept in-interface=sfp28-5 mac-protocol=ip \
    dst-address=239.10.5.0/24 ip-protocol=udp comment="camera 5, studio 2"
add chain=forward action=accept in-interface=sfp28-6 mac-protocol=ip \
    dst-address=239.10.6.0/24 ip-protocol=udp comment="camera 6, studio 2"
add chain=forward action=accept in-interface=sfp28-7 mac-protocol=ip \
    dst-address=239.10.7.0/24 ip-protocol=udp comment="graphics"
add chain=forward action=accept in-interface=sfp28-8 mac-protocol=ip \
    dst-address=239.10.8.0/24 ip-protocol=udp comment="playout 1"
add chain=forward action=accept in-interface=sfp28-9 mac-protocol=ip \
    dst-address=239.10.9.0/24 ip-protocol=udp comment="playout 2"
add chain=forward action=accept in-interface=sfp28-10 mac-protocol=ip \
    dst-address=239.10.10.0/24 ip-protocol=udp comment="master control"
add chain=forward action=accept in-interface=sfp28-11 mac-protocol=ip \
    dst-address=239.10.11.0/24 ip-protocol=udp comment="gateway"
add chain=forward action=accept in-interface=qsfp28-1-1 mac-protocol=ip \
    dst-address=239.10.17.0/24 ip-protocol=udp comment="vision mixer"
add chain=forward action=accept in-interface=sfp28-13 mac-protocol=ip \
    dst-address=224.0.1.129/32 ip-protocol=udp dst-port=319-320 comment="the clock"
add chain=forward action=accept mac-protocol=ip dst-address=224.0.1.129/32 ip-protocol=udp \
    dst-port=319 comment="questions to the clock"
add chain=forward action=drop comment="nobody else speaks"
add chain=input action=accept mac-protocol=ip dst-address=224.0.0.22/32 ip-protocol=igmp \
    comment="who wants what"
add chain=input action=drop comment="nothing else to the switch itself"
# ===== BLUE · step 1 · Two Switches That Never Meet =====
/system identity set name=BLUE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.23.10.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=media protocol-mode=none \
    comment="one switch, no loops possible, no spanning tree"
/interface bridge port
add bridge=media interface=sfp28-1 comment="camera 1, studio 1"
add bridge=media interface=sfp28-2 comment="camera 2, studio 1"
add bridge=media interface=sfp28-3 comment="camera 3, studio 1"
add bridge=media interface=sfp28-4 comment="camera 4, studio 2"
add bridge=media interface=sfp28-5 comment="camera 5, studio 2"
add bridge=media interface=sfp28-6 comment="camera 6, studio 2"
add bridge=media interface=sfp28-7 comment="graphics"
add bridge=media interface=sfp28-8 comment="playout 1"
add bridge=media interface=sfp28-9 comment="playout 2"
add bridge=media interface=sfp28-10 comment="master control"
add bridge=media interface=sfp28-11 comment="gateway"
add bridge=media interface=sfp28-12 comment="encoder to the transmitter"
add bridge=media interface=sfp28-13 comment="clock"
add bridge=media interface=qsfp28-1-1 comment="vision mixer"
add bridge=media interface=qsfp28-2-1 comment="multiviewer"
/ip address add address=10.23.10.21/24 interface=ether1 \
    comment="for the engineers. The media side has no address"
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 in-interface=ether1 \
    src-address=10.23.10.0/24
add chain=input action=drop
/system ntp client set enabled=yes servers=10.23.10.1
/interface ethernet set [find name~"sfp28-1[4-6]"] disabled=yes comment="spare: dark"
# ===== BLUE · step 2 · Ask, and Only Then Get =====
/interface bridge set media igmp-snooping=yes igmp-version=3 multicast-querier=yes
/interface bridge port set [find bridge=media] fast-leave=yes multicast-router=disabled \
    unknown-multicast-flood=no
# ===== BLUE · step 3 · One Port, One Voice =====
# for a router that forwards in software, like my lab. A CRS518 never looks at these lines:
# its switch chip needs the rules from step 3 of the post
/interface bridge filter
add chain=forward action=accept in-interface=sfp28-1 mac-protocol=ip \
    dst-address=239.20.1.0/24 ip-protocol=udp comment="camera 1, studio 1"
add chain=forward action=accept in-interface=sfp28-2 mac-protocol=ip \
    dst-address=239.20.2.0/24 ip-protocol=udp comment="camera 2, studio 1"
add chain=forward action=accept in-interface=sfp28-3 mac-protocol=ip \
    dst-address=239.20.3.0/24 ip-protocol=udp comment="camera 3, studio 1"
add chain=forward action=accept in-interface=sfp28-4 mac-protocol=ip \
    dst-address=239.20.4.0/24 ip-protocol=udp comment="camera 4, studio 2"
add chain=forward action=accept in-interface=sfp28-5 mac-protocol=ip \
    dst-address=239.20.5.0/24 ip-protocol=udp comment="camera 5, studio 2"
add chain=forward action=accept in-interface=sfp28-6 mac-protocol=ip \
    dst-address=239.20.6.0/24 ip-protocol=udp comment="camera 6, studio 2"
add chain=forward action=accept in-interface=sfp28-7 mac-protocol=ip \
    dst-address=239.20.7.0/24 ip-protocol=udp comment="graphics"
add chain=forward action=accept in-interface=sfp28-8 mac-protocol=ip \
    dst-address=239.20.8.0/24 ip-protocol=udp comment="playout 1"
add chain=forward action=accept in-interface=sfp28-9 mac-protocol=ip \
    dst-address=239.20.9.0/24 ip-protocol=udp comment="playout 2"
add chain=forward action=accept in-interface=sfp28-10 mac-protocol=ip \
    dst-address=239.20.10.0/24 ip-protocol=udp comment="master control"
add chain=forward action=accept in-interface=sfp28-11 mac-protocol=ip \
    dst-address=239.20.11.0/24 ip-protocol=udp comment="gateway"
add chain=forward action=accept in-interface=qsfp28-1-1 mac-protocol=ip \
    dst-address=239.20.17.0/24 ip-protocol=udp comment="vision mixer"
add chain=forward action=accept in-interface=sfp28-13 mac-protocol=ip \
    dst-address=224.0.1.129/32 ip-protocol=udp dst-port=319-320 comment="the clock"
add chain=forward action=accept mac-protocol=ip dst-address=224.0.1.129/32 ip-protocol=udp \
    dst-port=319 comment="questions to the clock"
add chain=forward action=drop comment="nobody else speaks"
add chain=input action=accept mac-protocol=ip dst-address=224.0.0.22/32 ip-protocol=igmp \
    comment="who wants what"
add chain=input action=drop comment="nothing else to the switch itself"
# ===== CORE · step 5 · The House =====
/system identity set name=CORE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.23.10.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface vlan
add name=CONTROL vlan-id=10 interface=sfp-sfpplus1 \
    comment="engineers, and the control ports of every device"
add name=EDIT vlan-id=30 interface=sfp-sfpplus1 comment="edit stations"
add name=OFFICE vlan-id=40 interface=sfp-sfpplus1 comment="desks"
add name=GUESTS vlan-id=50 interface=sfp-sfpplus1 comment="visitors and their phones"
/ip address
add address=10.23.10.1/24 interface=CONTROL
add address=10.23.30.1/24 interface=EDIT
add address=10.23.40.1/24 interface=OFFICE
add address=10.23.50.1/24 interface=GUESTS
add address=10.23.20.1/24 interface=sfp-sfpplus2 \
    comment="the file side of the playout servers"
add address=203.0.113.2/30 interface=ether1 comment="line A: people"
add address=198.51.100.2/30 interface=ether2 comment="line B: feeds"
/ip route add dst-address=0.0.0.0/0 gateway=203.0.113.1 \
    comment="people use line A, and only line A"
/ip pool
add name=edit ranges=10.23.30.100-10.23.30.250
add name=office ranges=10.23.40.100-10.23.40.250
add name=guests ranges=10.23.50.100-10.23.50.250
/ip dhcp-server
add name=edit interface=EDIT address-pool=edit lease-time=8h
add name=office interface=OFFICE address-pool=office lease-time=8h
add name=guests interface=GUESTS address-pool=guests lease-time=8h
/ip dhcp-server network
add address=10.23.30.0/24 gateway=10.23.30.1 dns-server=10.23.30.1
add address=10.23.40.0/24 gateway=10.23.40.1 dns-server=10.23.40.1
add address=10.23.50.0/24 gateway=10.23.50.1 dns-server=10.23.50.1
/interface list add name=people
/interface list member
add list=people interface=EDIT
add list=people interface=OFFICE
add list=people interface=GUESTS
/ip dns set servers=1.1.1.1,9.9.9.9 allow-remote-requests=yes
/system ntp client set enabled=yes servers=time.cloudflare.com
/system ntp server set enabled=yes
/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 in-interface=CONTROL
add chain=input action=accept protocol=udp dst-port=123 in-interface=CONTROL
add chain=input action=accept protocol=udp dst-port=53,67 in-interface-list=people
add chain=input action=accept protocol=tcp dst-port=53 in-interface-list=people
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related comment="answers"
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=people out-interface=ether1 \
    comment="people online, on line A"
add chain=forward action=accept in-interface=EDIT out-interface=sfp-sfpplus2 \
    dst-address=10.23.20.11-10.23.20.12 protocol=tcp dst-port=445 \
    comment="finished films to playout"
add chain=forward action=accept in-interface=CONTROL out-interface=sfp-sfpplus2 \
    protocol=tcp dst-port=443 comment="engineers to playout"
add chain=forward action=drop comment="everything else between zones"
# ===== CORE · step 6 · The Van Speaks Twice =====
/interface wireguard
add name=van-a listen-port=51821 mtu=1420 comment="answers on line A"
add name=van-b listen-port=51822 mtu=1420 comment="answers on line B"
/ip address
add address=10.23.71.1/30 interface=van-a
add address=10.23.72.1/30 interface=van-b
add address=10.23.60.1/24 interface=ether4 comment="the gateway: feeds arrive here"
/ip route
add dst-address=10.23.81.10/32 gateway=van-a comment="the van's first copy"
add dst-address=10.23.82.10/32 gateway=van-b comment="the van's second copy"
/routing table add name=line-b fib
/ip route add dst-address=0.0.0.0/0 gateway=198.51.100.1 routing-table=line-b
/routing rule
add dst-address=10.23.0.0/16 action=lookup table=main comment="inside is inside"
add src-address=198.51.100.2/32 action=lookup-only-in-table table=line-b \
    comment="what came on line B is answered on line B"
add src-address=10.23.60.0/24 action=lookup-only-in-table table=line-b \
    comment="the gateway belongs to line B"
# --- wait a few seconds, then: ---
/interface wireguard peers
add interface=van-a public-key="<van-a-pub>" allowed-address=10.23.71.2/32,10.23.81.10/32
add interface=van-b public-key="<van-b-pub>" allowed-address=10.23.72.2/32,10.23.82.10/32
/ip firewall filter
add chain=input action=accept protocol=udp dst-port=51821 in-interface=ether1 \
    place-before=[find comment="everything else to the router"]
add chain=input action=accept protocol=udp dst-port=51822 in-interface=ether2 \
    place-before=[find comment="everything else to the router"]
add chain=forward action=accept in-interface=van-a out-interface=ether4 \
    dst-address=10.23.60.11 protocol=udp dst-port=9000 comment="the van, first copy" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface=van-b out-interface=ether4 \
    dst-address=10.23.60.12 protocol=udp dst-port=9000 comment="the van, second copy" \
    place-before=[find comment="everything else between zones"]
add chain=forward action=accept in-interface=CONTROL out-interface=ether4 protocol=tcp \
    dst-port=443 comment="engineers to the gateway" \
    place-before=[find comment="everything else between zones"]
# ===== CORE · step 7 · A Booking, Not a Connection =====
/ip firewall nat add chain=dstnat in-interface=ether2 protocol=udp dst-port=9100 \
    src-address-list=booked action=dst-nat to-addresses=10.23.60.21
/ip firewall filter
add chain=forward action=drop in-interface=ether2 src-address-list=!booked \
    comment="no booking, no feed: also in the middle of one" \
    place-before=[find comment="answers"]
add chain=forward action=accept in-interface=ether2 out-interface=ether4 \
    dst-address=10.23.60.21 protocol=udp dst-port=9100 comment="a booked partner" \
    place-before=[find comment="everything else between zones"]
/system script add name=book policy=read,write,test source={
  # one match, one address, four hours. Change the address, run it, done
  /ip firewall address-list remove [find list=booked]
  /ip firewall address-list add list=booked address=192.0.2.10 timeout=4h
  :log warning "booked: 192.0.2.10 may deliver a feed for 4 hours"
}
# ===== VAN · step 6 · The Van Speaks Twice =====
/system identity set name=VAN
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.23.71.0/30,10.23.72.0/30
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip route
add dst-address=203.0.113.2/32 gateway=ether1 disabled=yes comment="to line A by 5G"
add dst-address=198.51.100.2/32 gateway=ether2 disabled=yes comment="to line B by satellite"
add dst-address=203.0.113.2/32 blackhole distance=250 \
    comment="no 5G: this copy does not borrow the satellite"
add dst-address=198.51.100.2/32 blackhole distance=250 \
    comment="no satellite: this copy does not borrow 5G"
/system ntp client set enabled=yes servers=time.cloudflare.com
/ip dhcp-client
add interface=ether1 default-route-distance=1 use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="to line A by 5G"] disabled=no gateway=($"gateway-address" \
    . "%ether1")
  }
}
add interface=ether2 default-route-distance=2 use-peer-ntp=no script={
  :if ($bound = 1) do={
    /ip route set [find comment="to line B by satellite"] disabled=no \
    gateway=($"gateway-address" . "%ether2")
  }
}
/interface wireguard
add name=line-a mtu=1420
add name=line-b mtu=1420
/ip address
add address=10.23.71.2/30 interface=line-a
add address=10.23.72.2/30 interface=line-b
add address=10.23.81.1/24 interface=ether3 comment="the encoder's first card"
add address=10.23.82.1/24 interface=ether4 comment="the encoder's second card"
/ip route
add dst-address=10.23.60.11/32 gateway=line-a comment="the first copy"
add dst-address=10.23.60.12/32 gateway=line-b comment="the second copy"
# --- wait a few seconds, then: ---
/interface wireguard peers
add interface=line-a public-key="<station-a-pub>" endpoint-address=203.0.113.2 \
    endpoint-port=51821 allowed-address=10.23.71.1/32,10.23.60.11/32 \
    persistent-keepalive=10s
add interface=line-b public-key="<station-b-pub>" endpoint-address=198.51.100.2 \
    endpoint-port=51822 allowed-address=10.23.72.1/32,10.23.60.12/32 \
    persistent-keepalive=10s
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.23.71.1 \
    in-interface=line-a
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.23.72.1 \
    in-interface=line-b
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=accept in-interface=ether3 src-address=10.23.81.10 \
    dst-address=10.23.60.11 protocol=udp dst-port=9000
add chain=forward action=accept in-interface=ether4 src-address=10.23.82.10 \
    dst-address=10.23.60.12 protocol=udp dst-port=9000
add chain=forward action=drop \
    comment="the van's network cable is not a way into the station"
