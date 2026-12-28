#!/bin/bash
# App Store ekran goruntulerinin oyun ici kareleri. Kullanim: cek.sh DIL KLASOR [ana|mercan]
# Dolu bir liman kurulur, kareler KLASOR/DIL_1..7.png olur. Sonra: python3 araclar/magaza/goruntu.py KLASOR
D=$1; export DIL=$1 CIKTI=$2
K='{"vinc1":6,"vinc1b":1,"kamyon1":7,"bant":5,"silo":4,"rihtim2":1,"mudur":4,"vinc2":4,"kamyon2":3,"ortu":3,"dolum":3,"romorkor":3,"acente":3,"ihracat":3,"atolye":3,"konteyner":1,"sts":4,"sts2":1,"istifci":5,"cekici":4,"saha":5,"soguk":2,"kapi":3,"tos":3,"sivi":1,"pompa":4,"boru":3,"tank":3,"temizlik":3,"vana":3,"kamyon3":4,"demiryolu":1,"vagon":3,"lokomotif":2,"istasyon":2,"derin":1,"dvinc":4,"dbant":3,"dyigin":3}'
BAS="{\"cagir\":\"menu_kapat\"},{\"durum\":{\"sv\":44,\"para\":4837200,\"kur\":$K,\"gorev\":34}},{\"hizli\":260},{\"bekle\":4}"
bak() { echo "{\"bak\":[$1]},{\"bekle\":0.5},{\"cek\":\"${D}_$2\"}"; }
if [ "$3" = mercan ]; then
  export LIMAN=mercan
  SENARYO="[$BAS,$(bak 60,-60,1000 6)]"
else
  SENARYO="[$BAS,$(bak 60,-70,1000 1),$(bak 112,-6,470 2),$(bak 196,-212,520 3),$(bak -150,-135,430 7),{\"bak\":[90,-60,700]},{\"bekle\":0.3},{\"cagir\":[\"sayfa_ac\",\"piyasa\"]},{\"bekle\":0.4},{\"cek\":\"${D}_5\"},{\"cagir\":\"sayfa_kapat\"},{\"saat\":21.5},{\"hava\":\"yagmur\"},{\"olay\":\"firtina\"},{\"bak\":[60,-70,760]},{\"bekle\":2},{\"cek\":\"${D}_4\"}]"
fi
export SENARYO
cd "$(dirname "$0")/../.." || exit 1
xvfb-run -a -s "-screen 0 2400x2400x24" godot --path . --fixed-fps 60 --audio-driver Dummy --resolution 1080x2346 res://test/goruntu/oyna.tscn 2>&1 | grep -iE "error|hata"
exit 0
