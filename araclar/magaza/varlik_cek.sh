#!/bin/bash
# App Store baslik ve arama gorsellerinin kareleri. Kullanim: varlik_cek.sh KLASOR
# Sonra: python3 araclar/magaza/varlik.py KLASOR/baslik.png KLASOR/arama.png
export CIKTI=$1
K=$(grep -m1 "^K=" "$(dirname "$0")/cek.sh" | cut -d"'" -f2)
BAS="{\"hikaye\":99},{\"cagir\":\"menu_kapat\"},{\"durum\":{\"sv\":44,\"para\":4837200,\"kur\":$K,\"gorev\":34}},{\"hizli\":260},{\"bekle\":4},{\"saat\":8.4},{\"bekle\":0.2},{\"cagir\":[\"set\",\"visible\",false]}"
cd "$(dirname "$0")/../.." || exit 1
cek() {
  SENARYO="[$BAS,{\"goz\":[$3],\"fov\":$4},{\"bekle\":0.2},{\"cek\":\"$1\"}]" \
    xvfb-run -a -s "-screen 0 3840x2600x24" godot --path . --fixed-fps 60 --audio-driver Dummy --resolution "$2" res://test/goruntu/oyna.tscn 2>&1 | grep -iE "error|hata"
}
cek baslik 3840x1646 206,40,-92,108,14,-8 49 &
cek arama 3840x2560 204,46,-98,112,-2,-14 56 &
wait
exit 0
