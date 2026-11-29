# 81voltd — QMI IMS Data service for umi

`81voltd` answers the modem's QMI IMS Data requests: the modem asks the AP
for an "ims" PDN, 81voltd creates it through ModemManager and hands the
assigned address back. Without it the SDX55 never gets an IMS PDN, and on a
network with no CS domain (China Telecom LTE) SMS has nowhere to go.

Upstream: <https://gitlab.com/flamingradian/81voltd>, pinned at `57a5a7f`.

## Patches (apply on top of upstream)

| Patch | Why |
| --- | --- |
| `0001-qrtr-any-node` | The umi modem is QRTR node 3, so ModemManager names its port `qrtr3`; upstream only recognised `qrtr0` and never attached to the modem. |
| `0002-use-ims-profile` | `CreateBearer` makes a fresh WDS profile which the modem rejects for IPv6 with `pdn-ipv6-call-disallowed`; start the PDN on the modem's own IMS profile (3GPP context 2) instead. Overridable with `UMI_IMS_PROFILE`. |
| `0003-configure-ims-bearer-iface` | ModemManager leaves the IMS netdev DOWN and addressless; outbound SMS over IMS needs it up with the network-assigned address. |

## Build

    git clone https://github.com/linux-msm/qmic && make -C qmic
    PATH=$PWD/qmic:$PATH ./build.sh

`build.sh` clones the pinned upstream, applies `patches/*`, builds with meson
and installs `../bin/81voltd`. The checked-in binary was built natively on
Debian trixie arm64 (libmm-glib 1.24, libqmi 1.36, libqrtr 1.2).

## Runtime

`systemd/81voltd.service` sets `UMI_IMS_PROFILE=2`,
`systemd/umi-ims-ifup.service` + `../scripts/umi-ims-ifup` keep the IMS
netdev configured. Both are installed and enabled by
`userpatches/customize-image.sh`.
