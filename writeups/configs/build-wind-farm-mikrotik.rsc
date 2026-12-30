# Build: The Wind Farm Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-wind-farm.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== STATION-A · step 1 · Five Boxes With an Address =====
/system identity set name=STATION-A
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=self protocol-mode=none \
    comment="an address that belongs to no cable"
/interface list add name=FIBRE
/interface list member
add list=FIBRE interface=ring
add list=FIBRE interface=link
/ip address
add address=10.40.255.11/32 interface=self
add address=10.40.1.1/30 interface=ring
add address=10.40.1.18/30 interface=link
# ===== STATION-A · step 2 · A Ring That Finds Its Way =====
/routing bfd configuration add interfaces=FIBRE min-tx=200ms min-rx=200ms multiplier=3
/routing ospf instance add name=hill version=2 router-id=10.40.255.11 \
    redistribute=connected,static out-filter-chain=hill
/routing ospf area add name=hill instance=hill area-id=0.0.0.0
/routing ospf interface-template
add area=hill interfaces=FIBRE type=ptp use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=hill interfaces=self passive
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=ospf in-interface-list=FIBRE
add chain=input action=accept protocol=udp dst-port=3784 in-interface-list=FIBRE \
    comment="BFD"
add chain=input action=accept protocol=icmp in-interface-list=FIBRE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=FIBRE \
    src-address=10.42.200.0/24
add chain=input action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=input action=drop comment="everything else"
/routing filter rule
add chain=hill rule="if (dst in 10.40.0.0/13 && dst-len == 24) { accept }"
add chain=hill rule="if (dst == 198.51.100.10/32) { accept } else { reject }"
# ===== STATION-A · step 3 · One Gateway, One Road to It =====
/interface bridge add name=house protocol-mode=none
/interface bridge port add bridge=house interface=station
/interface vlan
add name=PLANT vlan-id=10 interface=house comment="the plant controller, and nothing else"
add name=SERVERS vlan-id=20 interface=house \
    comment="the owner's server, which also keeps the logs"
/interface vrrp
add name=gw-plant interface=PLANT vrid=10 version=3
add name=gw-servers interface=SERVERS vrid=20 version=3
/ip address
add address=10.40.10.1/30 interface=PLANT comment="only for the two routers to talk"
add address=10.40.20.1/30 interface=SERVERS
add address=10.42.10.1/24 interface=gw-plant
add address=10.42.20.1/24 interface=gw-servers
/interface list add name=STATION
/interface list member
add list=STATION interface=PLANT
add list=STATION interface=SERVERS
/ip firewall filter add chain=input action=accept protocol=vrrp in-interface-list=STATION \
    place-before=[find chain=input comment="write it down"]
/ip route
add dst-address=10.42.10.0/24 gateway=10.40.1.17 distance=200 \
    comment="spare: B leads, but has not said so yet"
add dst-address=10.42.20.0/24 gateway=10.40.1.17 distance=200 comment="spare: the same"
# ===== STATION-A · step 4 · Four Owners, One Fibre =====
/ip firewall filter
add chain=forward action=accept in-interface-list=FIBRE out-interface-list=FIBRE \
    comment="passing by"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept src-address=10.42.10.10 dst-address=10.41.0.0/16 \
    protocol=tcp dst-port=502
add chain=forward action=accept src-address=10.42.10.10 dst-address=10.41.0.0/16 \
    protocol=icmp
add chain=forward action=accept src-address=10.42.20.10 dst-address=10.42.10.10 \
    protocol=tcp dst-port=502
add chain=forward action=accept src-address=10.42.3.10 dst-address=10.42.20.10 \
    protocol=tcp dst-port=443 \
    comment="the mast"
add chain=forward action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=forward action=drop comment="everything else"
# ===== STATION-A · step 5 · The Operator's Own Line =====
/interface list add name=GRID
/interface list member add list=GRID interface=grid
/ip address add address=10.43.0.2/30 interface=grid
/ip route add dst-address=10.43.200.0/24 gateway=10.43.0.1 check-gateway=ping \
    comment="the operator's own line"
/ip firewall filter
add chain=forward action=drop in-interface-list=GRID src-address=!10.43.200.0/24 \
    comment="false sender" \
    place-before=[find comment="passing by"]
add chain=forward action=accept src-address=10.43.200.0/24 dst-address=10.42.10.10 \
    protocol=tcp dst-port=2404 \
    comment="reduce, stop" \
    place-before=[find chain=forward comment="write it down"]
add chain=input action=accept protocol=icmp in-interface-list=GRID \
    place-before=[find chain=input comment="write it down"]
# ===== STATION-A · step 6 · The Internet Road =====
/ip address add address=203.0.113.2/30 interface=inet
/ip route
add dst-address=0.0.0.0/0 gateway=203.0.113.1 \
    comment="for this router only. The hill doesn't learn it"
add dst-address=10.0.0.0/8 blackhole distance=250 \
    comment="what has no road inside doesn't try the internet"
add dst-address=198.51.100.10/32 gateway=203.0.113.1 comment="the landlord's recorder"
/interface wireguard
add name=office listen-port=51820 mtu=1420
add name=maker listen-port=51821 mtu=1420
/interface list add name=OFFICE
/interface list member add list=OFFICE interface=office
/ip address
add address=10.40.9.2/30 interface=office
add address=10.40.9.10/30 interface=maker
# --- wait a few seconds, then: ---
/interface wireguard peers
add interface=office public-key="<office-key-a>" endpoint-address=192.0.2.2 \
    endpoint-port=51820 \
    allowed-address=10.42.200.0/24,10.40.9.1/32 persistent-keepalive=20s
add interface=maker public-key="<maker-key>" endpoint-address=192.0.2.6 \
    endpoint-port=51821 \
    allowed-address=10.41.200.0/24,10.40.9.9/32 persistent-keepalive=20s
/ip route
add dst-address=10.42.200.0/24 gateway=10.40.9.1 check-gateway=ping comment="the office"
add dst-address=10.41.200.0/24 gateway=10.40.9.9 check-gateway=ping comment="the maker"
/ip firewall nat add chain=srcnat src-address=10.44.0.0/16 out-interface=inet \
    action=masquerade
/ip firewall filter
add chain=forward action=drop in-interface-list=OFFICE src-address=!10.42.200.0/24 \
    comment="false sender" \
    place-before=[find comment="passing by"]
add chain=forward action=accept src-address=10.42.200.0/24 dst-address=10.42.20.10 \
    protocol=tcp dst-port=443 \
    comment="the owner's server" \
    place-before=[find chain=forward comment="write it down"]
add chain=forward action=accept src-address=10.42.200.0/24 dst-address=10.40.255.0/24 \
    protocol=tcp dst-port=22 \
    comment="every router" \
    place-before=[find chain=forward comment="write it down"]
add chain=input action=accept src-address=10.42.200.0/24 protocol=tcp dst-port=22 \
    in-interface-list=OFFICE \
    place-before=[find chain=input comment="write it down"]
add chain=input action=accept protocol=icmp in-interface-list=OFFICE \
    place-before=[find chain=input comment="write it down"]
add chain=forward action=drop in-interface=maker src-address=!10.41.200.0/24 \
    comment="false sender" \
    place-before=[find comment="passing by"]
add chain=forward action=accept in-interface=maker src-address=10.41.200.0/24 \
    dst-address=10.41.0.0/16 \
    protocol=tcp dst-port=8443 comment="the maker's own turbines" \
    place-before=[find chain=forward comment="write it down"]
add chain=forward action=accept src-address=10.44.2.10 dst-address=198.51.100.10 \
    out-interface=inet \
    protocol=tcp dst-port=443 comment="the camera's recorder" \
    place-before=[find chain=forward comment="write it down"]
add chain=input action=accept protocol=icmp in-interface=maker \
    place-before=[find chain=input comment="write it down"]
/system ntp client set enabled=yes servers=192.0.2.1,10.40.255.12
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=10
/ip firewall filter add chain=input action=accept protocol=udp dst-port=123 \
    in-interface-list=FIBRE \
    place-before=[find chain=input comment="write it down"]
# ===== STATION-A · step 9 · Nobody Drives Up =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  # a router with little storage keeps only what is in its folder "flash"
  :local dir ""
  :if ([:len [/file find name=flash]] > 0) do={ :set dir "flash/" }
  /system backup save name=($dir . "guard") dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={
    /system backup load name=[/file get [/file find name~"guard.backup"] name] password=""
  }
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name=undo]
  /file remove [find name~"guard.backup"]
  :log warning "change kept"
}
/system logging action add name=station target=remote remote=10.42.20.10 \
    src-address=10.40.255.11
/system logging
add topics=warning action=station
add topics=error action=station
add topics=critical action=station
add topics=account action=station
add topics=firewall action=station
/ip firewall filter add chain=forward action=accept src-address=10.40.255.0/24 \
    dst-address=10.42.20.10 \
    protocol=udp dst-port=514 comment="the diary" \
    place-before=[find chain=forward comment="write it down"]
# ===== STATION-B · step 1 · Five Boxes With an Address =====
/system identity set name=STATION-B
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=self protocol-mode=none \
    comment="an address that belongs to no cable"
/interface list add name=FIBRE
/interface list member
add list=FIBRE interface=ring
add list=FIBRE interface=link
/ip address
add address=10.40.255.12/32 interface=self
add address=10.40.1.14/30 interface=ring
add address=10.40.1.17/30 interface=link
# ===== STATION-B · step 2 · A Ring That Finds Its Way =====
/routing bfd configuration add interfaces=FIBRE min-tx=200ms min-rx=200ms multiplier=3
/routing ospf instance add name=hill version=2 router-id=10.40.255.12 \
    redistribute=connected,static out-filter-chain=hill
/routing ospf area add name=hill instance=hill area-id=0.0.0.0
/routing ospf interface-template
add area=hill interfaces=FIBRE type=ptp use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=hill interfaces=self passive
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=ospf in-interface-list=FIBRE
add chain=input action=accept protocol=udp dst-port=3784 in-interface-list=FIBRE \
    comment="BFD"
add chain=input action=accept protocol=icmp in-interface-list=FIBRE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=FIBRE \
    src-address=10.42.200.0/24
add chain=input action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=input action=drop comment="everything else"
/routing filter rule
add chain=hill rule="if (dst in 10.40.0.0/13 && dst-len == 24) { accept }"
add chain=hill rule="if (dst == 198.51.100.10/32) { accept } else { reject }"
# ===== STATION-B · step 3 · One Gateway, One Road to It =====
/interface bridge add name=house protocol-mode=none
/interface bridge port add bridge=house interface=station
/interface vlan
add name=PLANT vlan-id=10 interface=house comment="the plant controller, and nothing else"
add name=SERVERS vlan-id=20 interface=house \
    comment="the owner's server, which also keeps the logs"
/interface vrrp
add name=gw-plant interface=PLANT vrid=10 version=3
add name=gw-servers interface=SERVERS vrid=20 version=3
/ip address
add address=10.40.10.2/30 interface=PLANT comment="only for the two routers to talk"
add address=10.40.20.2/30 interface=SERVERS
add address=10.42.10.1/24 interface=gw-plant
add address=10.42.20.1/24 interface=gw-servers
/interface list add name=STATION
/interface list member
add list=STATION interface=PLANT
add list=STATION interface=SERVERS
/ip firewall filter add chain=input action=accept protocol=vrrp in-interface-list=STATION \
    place-before=[find chain=input comment="write it down"]
/ip route
add dst-address=10.41.0.0/16 gateway=10.40.1.18 distance=200 \
    comment="spare: I lead, but have no map yet"
# ===== STATION-B · step 4 · Four Owners, One Fibre =====
/ip firewall filter
add chain=forward action=accept in-interface-list=FIBRE out-interface-list=FIBRE \
    comment="passing by"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept src-address=10.42.10.10 dst-address=10.41.0.0/16 \
    protocol=tcp dst-port=502
add chain=forward action=accept src-address=10.42.10.10 dst-address=10.41.0.0/16 \
    protocol=icmp
add chain=forward action=accept src-address=10.42.20.10 dst-address=10.42.10.10 \
    protocol=tcp dst-port=502
add chain=forward action=accept src-address=10.42.3.10 dst-address=10.42.20.10 \
    protocol=tcp dst-port=443 \
    comment="the mast"
add chain=forward action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=forward action=drop comment="everything else"
# ===== STATION-B · step 7 · The Weak Road =====
/ip dhcp-client add interface=mobile use-peer-dns=no use-peer-ntp=no \
    comment="the modem on the roof"
/ip route add dst-address=10.0.0.0/8 blackhole distance=250
/interface wireguard
add name=office listen-port=51820 mtu=1420
add name=grid-vpn listen-port=51821 mtu=1420
/interface list
add name=OFFICE
add name=GRID
/interface list member
add list=OFFICE interface=office
add list=GRID interface=grid-vpn
/ip address
add address=10.40.9.6/30 interface=office
add address=10.43.0.6/30 interface=grid-vpn
# --- wait a few seconds, then: ---
/interface wireguard peers
add interface=office public-key="<office-key-b>" endpoint-address=192.0.2.2 \
    endpoint-port=51822 \
    allowed-address=10.42.200.0/24,10.40.9.5/32 persistent-keepalive=20s
add interface=grid-vpn public-key="<grid-key>" endpoint-address=192.0.2.6 \
    endpoint-port=51822 \
    allowed-address=10.43.200.0/24,10.43.0.5/32 persistent-keepalive=20s
/ip route
add dst-address=10.42.200.0/24 gateway=10.40.9.5 check-gateway=ping distance=120 \
    comment="the office, when A has no road to it"
add dst-address=10.43.200.0/24 gateway=10.43.0.5 check-gateway=ping distance=120 \
    comment="the operator, when its own line is gone"
/ip firewall filter
add chain=forward action=drop in-interface-list=OFFICE src-address=!10.42.200.0/24 \
    comment="false sender" \
    place-before=[find comment="passing by"]
add chain=forward action=accept src-address=10.42.200.0/24 dst-address=10.42.20.10 \
    protocol=tcp dst-port=443 \
    comment="the owner's server" \
    place-before=[find chain=forward comment="write it down"]
add chain=forward action=accept src-address=10.42.200.0/24 dst-address=10.40.255.0/24 \
    protocol=tcp dst-port=22 \
    comment="every router" \
    place-before=[find chain=forward comment="write it down"]
add chain=input action=accept src-address=10.42.200.0/24 protocol=tcp dst-port=22 \
    in-interface-list=OFFICE \
    place-before=[find chain=input comment="write it down"]
add chain=input action=accept protocol=icmp in-interface-list=OFFICE \
    place-before=[find chain=input comment="write it down"]
add chain=forward action=drop in-interface-list=GRID src-address=!10.43.200.0/24 \
    comment="false sender" \
    place-before=[find comment="passing by"]
add chain=forward action=accept src-address=10.43.200.0/24 dst-address=10.42.10.10 \
    protocol=tcp dst-port=2404 \
    comment="reduce, stop" \
    place-before=[find chain=forward comment="write it down"]
add chain=input action=accept protocol=icmp in-interface-list=GRID \
    place-before=[find chain=input comment="write it down"]
/system ntp client set enabled=yes servers=192.0.2.1,10.40.255.11
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=10
/ip firewall filter add chain=input action=accept protocol=udp dst-port=123 \
    in-interface-list=FIBRE \
    place-before=[find chain=input comment="write it down"]
# ===== STATION-B · step 9 · Nobody Drives Up =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  # a router with little storage keeps only what is in its folder "flash"
  :local dir ""
  :if ([:len [/file find name=flash]] > 0) do={ :set dir "flash/" }
  /system backup save name=($dir . "guard") dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={
    /system backup load name=[/file get [/file find name~"guard.backup"] name] password=""
  }
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name=undo]
  /file remove [find name~"guard.backup"]
  :log warning "change kept"
}
/system logging action add name=station target=remote remote=10.42.20.10 \
    src-address=10.40.255.12
/system logging
add topics=warning action=station
add topics=error action=station
add topics=critical action=station
add topics=account action=station
add topics=firewall action=station
/ip firewall filter add chain=forward action=accept src-address=10.40.255.0/24 \
    dst-address=10.42.20.10 \
    protocol=udp dst-port=514 comment="the diary" \
    place-before=[find chain=forward comment="write it down"]
# ===== TOWER-1 · step 1 · Five Boxes With an Address =====
/system identity set name=TOWER-1
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=self protocol-mode=none \
    comment="an address that belongs to no cable"
/interface list add name=FIBRE
/interface list member
add list=FIBRE interface=west
add list=FIBRE interface=east
/ip address
add address=10.40.255.1/32 interface=self
add address=10.40.1.2/30 interface=west
add address=10.40.1.5/30 interface=east
add address=10.41.1.1/24 interface=turbine comment="the maker's controller"
add address=10.45.1.1/24 interface=service comment="the technician's socket"
# ===== TOWER-1 · step 2 · A Ring That Finds Its Way =====
/routing bfd configuration add interfaces=FIBRE min-tx=200ms min-rx=200ms multiplier=3
/routing ospf instance add name=hill version=2 router-id=10.40.255.1
/routing ospf area add name=hill instance=hill area-id=0.0.0.0
/routing ospf interface-template
add area=hill interfaces=FIBRE type=ptp use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=hill interfaces=self,turbine,service passive
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=ospf in-interface-list=FIBRE
add chain=input action=accept protocol=udp dst-port=3784 in-interface-list=FIBRE \
    comment="BFD"
add chain=input action=accept protocol=icmp in-interface-list=FIBRE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=FIBRE \
    src-address=10.42.200.0/24
add chain=input action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=input action=drop comment="everything else"
# ===== TOWER-1 · step 4 · Four Owners, One Fibre =====
/ip firewall filter
add chain=forward action=accept in-interface-list=FIBRE out-interface-list=FIBRE \
    comment="passing by: the tower at the other end decides"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=tcp dst-port=502 comment="plant controller"
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=icmp icmp-options=8:0
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.41.200.0/24 \
    protocol=tcp dst-port=8443 comment="the maker"
add chain=forward action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=forward action=drop comment="everything else"
# ===== TOWER-1 · step 6 · The Internet Road =====
/system ntp client set enabled=yes servers=10.40.255.11,10.40.255.12
# ===== TOWER-1 · step 8 · The Technician's Socket =====
/ip pool add name=service ranges=10.45.1.10-10.45.1.20
/ip dhcp-server add name=service interface=service address-pool=service lease-time=10m
/ip dhcp-server network add address=10.45.1.0/24 gateway=10.45.1.1
/ip firewall filter
add chain=input action=accept protocol=udp dst-port=67 in-interface=service \
    place-before=[find chain=input comment="write it down"]
add chain=forward action=accept in-interface=service out-interface=turbine \
    src-address-list=open \
    protocol=tcp dst-port=8443 comment="this turbine, and only this one" \
    place-before=[find comment="plant controller"]
add chain=forward action=drop in-interface=service src-address-list=!open log=yes \
    log-prefix="SOCKET SHUT" \
    comment="shut also cuts" \
    place-before=[find comment="passing by: the tower at the other end decides"]
add chain=forward action=drop out-interface=service dst-address-list=!open \
    place-before=[find comment="passing by: the tower at the other end decides"]
/system script
add name=open-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  /ip firewall address-list add list=open address=10.45.1.0/24 timeout=4h
  :log warning "the socket in tower 1 is open for 4 hours"
}
add name=shut-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  :log warning "the socket in tower 1 is shut"
}
# ===== TOWER-1 · step 9 · Nobody Drives Up =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  # a router with little storage keeps only what is in its folder "flash"
  :local dir ""
  :if ([:len [/file find name=flash]] > 0) do={ :set dir "flash/" }
  /system backup save name=($dir . "guard") dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={
    /system backup load name=[/file get [/file find name~"guard.backup"] name] password=""
  }
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name=undo]
  /file remove [find name~"guard.backup"]
  :log warning "change kept"
}
/system logging action add name=station target=remote remote=10.42.20.10 \
    src-address=10.40.255.1
/system logging
add topics=warning action=station
add topics=error action=station
add topics=critical action=station
add topics=account action=station
add topics=firewall action=station
# ===== TOWER-2 · step 1 · Five Boxes With an Address =====
/system identity set name=TOWER-2
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=self protocol-mode=none \
    comment="an address that belongs to no cable"
/interface list add name=FIBRE
/interface list member
add list=FIBRE interface=west
add list=FIBRE interface=east
/ip address
add address=10.40.255.2/32 interface=self
add address=10.40.1.6/30 interface=west
add address=10.40.1.9/30 interface=east
add address=10.41.2.1/24 interface=turbine comment="the maker's controller"
add address=10.45.2.1/24 interface=service comment="the technician's socket"
add address=10.44.2.1/24 interface=camera comment="the landlord's camera"
# ===== TOWER-2 · step 2 · A Ring That Finds Its Way =====
/routing bfd configuration add interfaces=FIBRE min-tx=200ms min-rx=200ms multiplier=3
/routing ospf instance add name=hill version=2 router-id=10.40.255.2
/routing ospf area add name=hill instance=hill area-id=0.0.0.0
/routing ospf interface-template
add area=hill interfaces=FIBRE type=ptp use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=hill interfaces=self,turbine,service,camera passive
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=ospf in-interface-list=FIBRE
add chain=input action=accept protocol=udp dst-port=3784 in-interface-list=FIBRE \
    comment="BFD"
add chain=input action=accept protocol=icmp in-interface-list=FIBRE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=FIBRE \
    src-address=10.42.200.0/24
add chain=input action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=input action=drop comment="everything else"
# ===== TOWER-2 · step 4 · Four Owners, One Fibre =====
/ip firewall filter
add chain=forward action=accept in-interface-list=FIBRE out-interface-list=FIBRE \
    comment="passing by: the tower at the other end decides"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=tcp dst-port=502 comment="plant controller"
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=icmp icmp-options=8:0
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.41.200.0/24 \
    protocol=tcp dst-port=8443 comment="the maker"
add chain=forward action=accept in-interface=camera out-interface-list=FIBRE \
    src-address=10.44.2.10 \
    dst-address=198.51.100.10 protocol=tcp dst-port=443 comment="the camera's recorder"
add chain=forward action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=forward action=drop comment="everything else"
# ===== TOWER-2 · step 6 · The Internet Road =====
/system ntp client set enabled=yes servers=10.40.255.11,10.40.255.12
# ===== TOWER-2 · step 8 · The Technician's Socket =====
/ip pool add name=service ranges=10.45.2.10-10.45.2.20
/ip dhcp-server add name=service interface=service address-pool=service lease-time=10m
/ip dhcp-server network add address=10.45.2.0/24 gateway=10.45.2.1
/ip firewall filter
add chain=input action=accept protocol=udp dst-port=67 in-interface=service \
    place-before=[find chain=input comment="write it down"]
add chain=forward action=accept in-interface=service out-interface=turbine \
    src-address-list=open \
    protocol=tcp dst-port=8443 comment="this turbine, and only this one" \
    place-before=[find comment="plant controller"]
add chain=forward action=drop in-interface=service src-address-list=!open log=yes \
    log-prefix="SOCKET SHUT" \
    comment="shut also cuts" \
    place-before=[find comment="passing by: the tower at the other end decides"]
add chain=forward action=drop out-interface=service dst-address-list=!open \
    place-before=[find comment="passing by: the tower at the other end decides"]
/system script
add name=open-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  /ip firewall address-list add list=open address=10.45.2.0/24 timeout=4h
  :log warning "the socket in tower 2 is open for 4 hours"
}
add name=shut-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  :log warning "the socket in tower 2 is shut"
}
# ===== TOWER-2 · step 9 · Nobody Drives Up =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  # a router with little storage keeps only what is in its folder "flash"
  :local dir ""
  :if ([:len [/file find name=flash]] > 0) do={ :set dir "flash/" }
  /system backup save name=($dir . "guard") dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={
    /system backup load name=[/file get [/file find name~"guard.backup"] name] password=""
  }
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name=undo]
  /file remove [find name~"guard.backup"]
  :log warning "change kept"
}
/system logging action add name=station target=remote remote=10.42.20.10 \
    src-address=10.40.255.2
/system logging
add topics=warning action=station
add topics=error action=station
add topics=critical action=station
add topics=account action=station
add topics=firewall action=station
# ===== TOWER-3 · step 1 · Five Boxes With an Address =====
/system identity set name=TOWER-3
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=self protocol-mode=none \
    comment="an address that belongs to no cable"
/interface list add name=FIBRE
/interface list member
add list=FIBRE interface=west
add list=FIBRE interface=east
/ip address
add address=10.40.255.3/32 interface=self
add address=10.40.1.10/30 interface=west
add address=10.40.1.13/30 interface=east
add address=10.41.3.1/24 interface=turbine comment="the maker's controller"
add address=10.45.3.1/24 interface=service comment="the technician's socket"
add address=10.42.3.1/24 interface=mast comment="wind and temperature"
# ===== TOWER-3 · step 2 · A Ring That Finds Its Way =====
/routing bfd configuration add interfaces=FIBRE min-tx=200ms min-rx=200ms multiplier=3
/routing ospf instance add name=hill version=2 router-id=10.40.255.3
/routing ospf area add name=hill instance=hill area-id=0.0.0.0
/routing ospf interface-template
add area=hill interfaces=FIBRE type=ptp use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=hill interfaces=self,turbine,service,mast passive
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=ospf in-interface-list=FIBRE
add chain=input action=accept protocol=udp dst-port=3784 in-interface-list=FIBRE \
    comment="BFD"
add chain=input action=accept protocol=icmp in-interface-list=FIBRE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=FIBRE \
    src-address=10.42.200.0/24
add chain=input action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=input action=drop comment="everything else"
# ===== TOWER-3 · step 4 · Four Owners, One Fibre =====
/ip firewall filter
add chain=forward action=accept in-interface-list=FIBRE out-interface-list=FIBRE \
    comment="passing by: the tower at the other end decides"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=tcp dst-port=502 comment="plant controller"
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.42.10.10 \
    protocol=icmp icmp-options=8:0
add chain=forward action=accept in-interface-list=FIBRE out-interface=turbine \
    src-address=10.41.200.0/24 \
    protocol=tcp dst-port=8443 comment="the maker"
add chain=forward action=accept in-interface=mast out-interface-list=FIBRE \
    src-address=10.42.3.10 \
    dst-address=10.42.20.10 protocol=tcp dst-port=443 \
    comment="the weather goes to the owner's server"
add chain=forward action=log log-prefix="REFUSED" limit=10/1m,10:packet \
    comment="write it down"
add chain=forward action=drop comment="everything else"
# ===== TOWER-3 · step 6 · The Internet Road =====
/system ntp client set enabled=yes servers=10.40.255.11,10.40.255.12
# ===== TOWER-3 · step 8 · The Technician's Socket =====
/ip pool add name=service ranges=10.45.3.10-10.45.3.20
/ip dhcp-server add name=service interface=service address-pool=service lease-time=10m
/ip dhcp-server network add address=10.45.3.0/24 gateway=10.45.3.1
/ip firewall filter
add chain=input action=accept protocol=udp dst-port=67 in-interface=service \
    place-before=[find chain=input comment="write it down"]
add chain=forward action=accept in-interface=service out-interface=turbine \
    src-address-list=open \
    protocol=tcp dst-port=8443 comment="this turbine, and only this one" \
    place-before=[find comment="plant controller"]
add chain=forward action=drop in-interface=service src-address-list=!open log=yes \
    log-prefix="SOCKET SHUT" \
    comment="shut also cuts" \
    place-before=[find comment="passing by: the tower at the other end decides"]
add chain=forward action=drop out-interface=service dst-address-list=!open \
    place-before=[find comment="passing by: the tower at the other end decides"]
/system script
add name=open-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  /ip firewall address-list add list=open address=10.45.3.0/24 timeout=4h
  :log warning "the socket in tower 3 is open for 4 hours"
}
add name=shut-socket policy=read,write,test source={
  /ip firewall address-list remove [find list=open]
  :log warning "the socket in tower 3 is shut"
}
# ===== TOWER-3 · step 9 · Nobody Drives Up =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  # a router with little storage keeps only what is in its folder "flash"
  :local dir ""
  :if ([:len [/file find name=flash]] > 0) do={ :set dir "flash/" }
  /system backup save name=($dir . "guard") dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={
    /system backup load name=[/file get [/file find name~"guard.backup"] name] password=""
  }
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name=undo]
  /file remove [find name~"guard.backup"]
  :log warning "change kept"
}
/system logging action add name=station target=remote remote=10.42.20.10 \
    src-address=10.40.255.3
/system logging
add topics=warning action=station
add topics=error action=station
add topics=critical action=station
add topics=account action=station
add topics=firewall action=station
# ===== OFFICE · step 6 · The Internet Road =====
/system identity set name=OFFICE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.42.200.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address
add address=192.0.2.2/30 interface=wan
add address=10.42.200.1/24 interface=lan
/ip route
add dst-address=0.0.0.0/0 gateway=192.0.2.1
add dst-address=10.0.0.0/8 blackhole distance=250
/interface wireguard add name=hill-a listen-port=51820 mtu=1420
/ip address add address=10.40.9.1/30 interface=hill-a
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=tcp dst-port=22 in-interface=lan
add chain=input action=accept protocol=udp dst-port=51820,51822 in-interface=wan
add chain=input action=accept protocol=icmp in-interface=hill-a
add chain=input action=drop comment="refused at the office"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=lan src-address=10.42.200.0/24 \
    dst-address=10.40.0.0/13
add chain=forward action=drop comment="nobody on the hill opens anything in the office"
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=hill-a public-key="<a-office-key>" \
    allowed-address=10.40.0.0/13 \
    comment="no address here: the hill calls"
/ip route add dst-address=10.40.0.0/13 gateway=10.40.9.2 check-gateway=ping
# ===== OFFICE · step 7 · The Weak Road =====
/interface wireguard add name=hill-b listen-port=51822 mtu=1420
/ip address add address=10.40.9.5/30 interface=hill-b
/ip firewall filter add chain=input action=accept protocol=icmp in-interface=hill-b \
    place-before=[find comment="refused at the office"]
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=hill-b public-key="<b-office-key>" \
    allowed-address=10.40.0.0/13
/ip route add dst-address=10.40.0.0/13 gateway=10.40.9.6 check-gateway=ping distance=2
