# Build: The Embassy Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-embassy.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== RED-GW · step 1 · Three Networks That Share Nothing =====
/system identity set name=RED-GW
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip service set ssh address=10.60.10.0/24
/ip address
add address=10.60.10.1/24 interface=lan comment="RED computers"
add address=10.60.254.1/30 interface=gray comment="ciphertext only"
# ===== RED-GW · step 3 · The Inner Layer =====
/certificate import file-name=red.p12 passphrase="********"
/file remove [find name=red.p12]
/ip ipsec profile add name=inner enc-algorithm=aes-256 hash-algorithm=sha384 \
    prf-algorithm=sha384 \
    dh-group=ecp384 dpd-interval=10s dpd-maximum-failures=3 lifetime=8h
/ip ipsec proposal add name=inner enc-algorithms=aes-256-gcm auth-algorithms="" \
    pfs-group=ecp384 lifetime=1h
/ip ipsec peer add name=far address=10.60.254.2/32 local-address=10.60.254.1 \
    exchange-mode=ike2 profile=inner
/ip ipsec identity add peer=far auth-method=digital-signature certificate=red.p12_0 \
    my-id=fqdn:red.red remote-id=fqdn:hqr.red match-by=remote-id
/ip ipsec policy
set [find default=yes] disabled=yes
add peer=far tunnel=yes src-address=10.60.10.0/24 dst-address=10.61.10.0/24 proposal=inner \
    level=require
/ip route add dst-address=10.61.10.0/24 gateway=10.60.254.2
# ===== RED-GW · step 4 · No Tunnel, No Traffic =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept in-interface=gray src-address=10.60.254.2 protocol=udp \
    dst-port=500,4500
add chain=input action=accept in-interface=gray src-address=10.60.254.2 protocol=ipsec-esp
add chain=input action=accept in-interface=lan protocol=icmp
add chain=input action=accept in-interface=lan protocol=tcp dst-port=22
add chain=input action=drop
add chain=output action=accept out-interface=lan
add chain=output action=accept out-interface=gray dst-address=10.60.254.2 protocol=udp \
    dst-port=500,4500
add chain=output action=accept out-interface=gray dst-address=10.60.254.2 protocol=ipsec-esp
add chain=output action=drop log=yes log-prefix="SPOKE"
add chain=forward action=drop out-interface=gray ipsec-policy=out,none log=yes \
    log-prefix="CLEAR" comment="never in clear"
add chain=forward action=drop in-interface=gray ipsec-policy=in,none
add chain=forward action=accept connection-state=established,related
add chain=forward action=accept in-interface=lan out-interface=gray protocol=tcp \
    dst-port=443 dst-address=10.61.10.10
add chain=forward action=drop
/ip firewall mangle add chain=forward action=change-mss new-mss=1240 protocol=tcp \
    tcp-flags=syn tcp-mss=1241-65535
# ===== RED-GW · step 7 · Noticing Hands on the Box =====
/system logging action add name=keep target=disk disk-file-name=events \
    disk-lines-per-file=5000 disk-file-count=4
/system logging
add topics=critical action=keep
add topics=system action=keep
add topics=interface action=keep
add topics=script action=keep
/system script add name=seal policy=read,write,policy,test,sensitive,ftp source={
  /export file=seal
  :delay 3s
  :local t [/file get seal.rsc contents]
  /file remove seal.rsc
  # RouterOS lists this section or leaves it out, depending on when it was last asked: not
  # a change
  :local k [:find $t "\n/system keymat-provider"]
  :if ([:typeof $k] = "num") do={
    :local e [:find $t "\n/" ($k + 1)]
    :if ([:typeof $e] != "num") do={ :set e ([:len $t] - 1) }
    :set t ([:pick $t 0 $k] . [:pick $t $e [:len $t]])
  }
  :global print [:convert [:pick $t [:find $t "\n"] [:len $t]] transform=md5 to=hex]
  :log warning ("sealed: configuration fingerprint is " . $print)
}
/system scheduler
add name=booted start-time=startup policy=read,write,policy,test \
    on-event=":log error \"THIS BOX WAS RESTARTED: check the seal on the case\""
# ===== RED-GW · step 9 · Ten Minutes =====
/system script add name=wipe policy=read,write,policy,test,reboot,sensitive source={
  :global armed
  :if ($armed != "yes, wipe it") do={ :log error "wipe called but not armed"; :error \
      "not armed" }
  /ip ipsec identity remove [find]
  /ip ipsec installed-sa flush
  /certificate remove [find]
  /system reset-configuration no-defaults=yes skip-backup=yes
}
# ===== BLACK-GW · step 1 · Three Networks That Share Nothing =====
/system identity set name=BLACK-GW
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip service disable ssh
/ip address
add address=198.51.100.2/30 interface=wan
add address=10.60.255.1/29 interface=gray comment="ciphertext only"
# ===== BLACK-GW · step 2 · The Outer Layer =====
/ip route add dst-address=203.0.113.2/32 gateway=198.51.100.1 \
    comment="the only address this box knows outside"
/interface wireguard add name=outer listen-port=51820 mtu=1420
/ip address add address=10.60.253.1/30 interface=outer
/ip route add dst-address=10.60.255.8/29 gateway=outer
/ip firewall filter
add chain=input action=accept protocol=udp in-interface=wan src-address=203.0.113.2 \
    src-port=51820 dst-port=51820
add chain=input action=drop
add chain=output action=accept protocol=udp out-interface=wan dst-address=203.0.113.2 \
    src-port=51820 dst-port=51820
add chain=output action=drop log=yes log-prefix="SPOKE"
add chain=forward action=accept in-interface=gray out-interface=outer protocol=udp \
    src-port=4501 dst-port=4501
add chain=forward action=accept in-interface=outer out-interface=gray protocol=udp \
    src-port=4501 dst-port=4501
add chain=forward action=drop log=yes log-prefix="STRAY"
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=outer public-key="<hqb-pub>" \
    endpoint-address=203.0.113.2 endpoint-port=51820 \
    allowed-address=10.60.255.8/29,10.60.253.2/32 \
    persistent-keepalive=25s
# ===== BLACK-GW · step 7 · Noticing Hands on the Box =====
/system logging action add name=keep target=disk disk-file-name=events \
    disk-lines-per-file=5000 disk-file-count=4
/system logging
add topics=critical action=keep
add topics=system action=keep
add topics=interface action=keep
add topics=script action=keep
/system script add name=seal policy=read,write,policy,test,sensitive,ftp source={
  /export file=seal
  :delay 3s
  :local t [/file get seal.rsc contents]
  /file remove seal.rsc
  # RouterOS lists this section or leaves it out, depending on when it was last asked: not
  # a change
  :local k [:find $t "\n/system keymat-provider"]
  :if ([:typeof $k] = "num") do={
    :local e [:find $t "\n/" ($k + 1)]
    :if ([:typeof $e] != "num") do={ :set e ([:len $t] - 1) }
    :set t ([:pick $t 0 $k] . [:pick $t $e [:len $t]])
  }
  :global print [:convert [:pick $t [:find $t "\n"] [:len $t]] transform=md5 to=hex]
  :log warning ("sealed: configuration fingerprint is " . $print)
}
/system scheduler
add name=booted start-time=startup policy=read,write,policy,test \
    on-event=":log error \"THIS BOX WAS RESTARTED: check the seal on the case\""
# ===== BLACK-GW · step 9 · Ten Minutes =====
/system script add name=wipe policy=read,write,policy,test,reboot,sensitive source={
  :global armed
  :if ($armed != "yes, wipe it") do={ :log error "wipe called but not armed"; :error \
      "not armed" }
  /interface wireguard remove [find]
  /system reset-configuration no-defaults=yes skip-backup=yes
}
# ===== OFFICE-GW · step 6 · The Office Side =====
/system identity set name=OFFICE-GW
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address add address=198.51.100.6/30 interface=wan
/interface vlan
add name=OFFICE vlan-id=10 interface=lan
add name=BOOTH vlan-id=20 interface=lan
add name=WAITING vlan-id=30 interface=lan
/ip address
add address=10.62.10.1/24 interface=OFFICE
add address=10.62.20.1/24 interface=BOOTH
add address=10.62.30.1/24 interface=WAITING
/interface wireguard add name=ministry listen-port=51830 mtu=1420
/ip address add address=10.62.255.1/30 interface=ministry
/ip route add dst-address=203.0.113.6/32 gateway=198.51.100.5 comment="the tunnel itself"
/ip route add dst-address=0.0.0.0/0 gateway=ministry \
    comment="everything else goes inside it"
/ip route add dst-address=0.0.0.0/0 blackhole distance=250 comment="no tunnel, no internet"
/routing table add name=guests fib
/ip route add dst-address=0.0.0.0/0 gateway=198.51.100.5 routing-table=guests
/routing rule add src-address=10.62.30.0/24 action=lookup-only-in-table table=guests
/ip dns set servers=10.63.10.1 allow-remote-requests=yes
/ip firewall nat add chain=srcnat out-interface=wan src-address=10.62.30.0/24 \
    action=masquerade
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=udp dst-port=51830 in-interface=wan \
    src-address=203.0.113.6
add chain=input action=accept protocol=udp dst-port=53 in-interface=OFFICE
add chain=input action=accept protocol=udp dst-port=53 in-interface=BOOTH
add chain=input action=accept protocol=tcp dst-port=22 in-interface=OFFICE
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=OFFICE out-interface=ministry
add chain=forward action=accept in-interface=BOOTH out-interface=ministry protocol=tcp \
    dst-port=443 \
    dst-address=10.63.10.10 comment="a booth talks to the visa server and nothing else"
add chain=forward action=accept in-interface=WAITING out-interface=wan
add chain=forward action=drop
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=ministry public-key="<hqc-pub>" \
    endpoint-address=203.0.113.6 \
    endpoint-port=51830 allowed-address=0.0.0.0/0 persistent-keepalive=25s
# ===== MIN-RED · step 1 · Three Networks That Share Nothing =====
/system identity set name=MIN-RED
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip service set ssh address=10.61.10.0/24
/ip address
add address=10.61.10.1/24 interface=lan comment="RED computers"
add address=10.60.254.2/30 interface=gray comment="ciphertext only"
# ===== MIN-RED · step 3 · The Inner Layer =====
/ip ipsec profile add name=inner enc-algorithm=aes-256 hash-algorithm=sha384 \
    prf-algorithm=sha384 \
    dh-group=ecp384 dpd-interval=10s dpd-maximum-failures=3 lifetime=8h
/ip ipsec proposal add name=inner enc-algorithms=aes-256-gcm auth-algorithms="" \
    pfs-group=ecp384 lifetime=1h
/ip ipsec peer add name=far address=10.60.254.1/32 local-address=10.60.254.2 \
    exchange-mode=ike2 profile=inner passive=yes
/ip ipsec identity add peer=far auth-method=digital-signature certificate=hqr \
    my-id=fqdn:hqr.red remote-id=fqdn:red.red match-by=remote-id
/ip ipsec policy
set [find default=yes] disabled=yes
add peer=far tunnel=yes src-address=10.61.10.0/24 dst-address=10.60.10.0/24 proposal=inner \
    level=require
/ip route add dst-address=10.60.10.0/24 gateway=10.60.254.1
# ===== MIN-RED · step 4 · No Tunnel, No Traffic =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept in-interface=gray src-address=10.60.254.1 protocol=udp \
    dst-port=500,4500
add chain=input action=accept in-interface=gray src-address=10.60.254.1 protocol=ipsec-esp
add chain=input action=accept in-interface=lan protocol=icmp
add chain=input action=accept in-interface=lan protocol=tcp dst-port=22
add chain=input action=drop
add chain=output action=accept out-interface=lan
add chain=output action=accept out-interface=gray dst-address=10.60.254.1 protocol=udp \
    dst-port=500,4500
add chain=output action=accept out-interface=gray dst-address=10.60.254.1 protocol=ipsec-esp
add chain=output action=drop log=yes log-prefix="SPOKE"
add chain=forward action=drop out-interface=gray ipsec-policy=out,none log=yes \
    log-prefix="CLEAR" comment="never in clear"
add chain=forward action=drop in-interface=gray ipsec-policy=in,none
add chain=forward action=accept connection-state=established,related
add chain=forward action=accept in-interface=gray out-interface=lan protocol=tcp \
    dst-port=443 dst-address=10.61.10.10
add chain=forward action=drop
/ip firewall mangle add chain=forward action=change-mss new-mss=1240 protocol=tcp \
    tcp-flags=syn tcp-mss=1241-65535
# ===== MIN-RED · step 9 · Ten Minutes =====
/system script add name=cut-embassy policy=read,write,policy,test source={
  /certificate issued-revoke [find common-name=red.red]
  /ip ipsec identity disable [find peer=far]
  /ip ipsec active-peers kill-connections
  /ip ipsec installed-sa flush
  :log warning "embassy inner certificate revoked"
}
# ===== MIN-BLACK · step 1 · Three Networks That Share Nothing =====
/system identity set name=MIN-BLACK
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip service disable ssh
/ip address
add address=203.0.113.2/30 interface=wan
add address=10.60.255.9/29 interface=gray comment="ciphertext only"
# ===== MIN-BLACK · step 2 · The Outer Layer =====
/ip route add dst-address=198.51.100.2/32 gateway=203.0.113.1 \
    comment="the only address this box knows outside"
/interface wireguard add name=outer listen-port=51820 mtu=1420
/ip address add address=10.60.253.2/30 interface=outer
/ip route add dst-address=10.60.255.0/29 gateway=outer
/ip firewall filter
add chain=input action=accept protocol=udp in-interface=wan src-address=198.51.100.2 \
    src-port=51820 dst-port=51820
add chain=input action=drop
add chain=output action=accept protocol=udp out-interface=wan dst-address=198.51.100.2 \
    src-port=51820 dst-port=51820
add chain=output action=drop log=yes log-prefix="SPOKE"
add chain=forward action=accept in-interface=gray out-interface=outer protocol=udp \
    src-port=4501 dst-port=4501
add chain=forward action=accept in-interface=outer out-interface=gray protocol=udp \
    src-port=4501 dst-port=4501
add chain=forward action=drop log=yes log-prefix="STRAY"
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=outer public-key="<blk-pub>" \
    endpoint-address=198.51.100.2 endpoint-port=51820 \
    allowed-address=10.60.255.0/29,10.60.253.1/32 \
    persistent-keepalive=25s
# ===== MIN-BLACK · step 9 · Ten Minutes =====
/system script add name=cut-embassy policy=read,write,policy,test source={
  /interface wireguard peers remove [find interface=outer]
  :log warning "embassy outer key refused from now on"
}
# ===== MIN-OFFICE · step 6 · The Office Side =====
/system identity set name=MIN-OFFICE
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address add address=203.0.113.6/30 interface=wan
/ip address add address=10.63.10.1/24 interface=lan
/interface wireguard add name=ministry listen-port=51830 mtu=1420
/ip address add address=10.62.255.2/30 interface=ministry
/ip route add dst-address=0.0.0.0/0 gateway=203.0.113.5
/ip dns set servers=9.9.9.9 use-doh-server="" allow-remote-requests=yes
/ip route add dst-address=10.62.0.0/19 gateway=ministry
/ip firewall nat add chain=srcnat out-interface=wan src-address=10.62.0.0/19 \
    action=masquerade
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=udp dst-port=51830 in-interface=wan \
    src-address=198.51.100.6
add chain=input action=accept protocol=udp dst-port=53 in-interface=ministry \
    src-address=10.62.255.1
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=accept in-interface=ministry
add chain=forward action=drop
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=ministry public-key="<con-pub>" \
    endpoint-address=198.51.100.6 \
    endpoint-port=51830 allowed-address=10.62.0.0/16 persistent-keepalive=25s
