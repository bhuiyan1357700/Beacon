#!/usr/bin/env bash
# 神戸市の歩ける道を、Overpass API から 4×4 のマスに分けて取ってくる。
# （1回で全部を取ると、サーバーが重くて断られる。市の境界での絞り込みも重いので、
#   四角の範囲で取る。となりの市の道も少し入るが、ルート計算には問題ない）
#
# 使い方：bash tools/overpass_kobe_walk_tiles.sh <保存するフォルダ（Windows の形）>
# 取ったあと：python tools/build_road_graph.py <フォルダ>/kobe_walk_*.json assets/data/kobe_roads.bin.gz
set -u
OUT="$1"
# 神戸市をおおう四角（南西 34.58,134.94 〜 北東 34.94,135.32）
LATS=(34.58 34.67 34.76 34.85 34.94)
LNGS=(134.94 135.035 135.13 135.225 135.32)
FILTER='["highway"]["highway"!~"^(motorway|motorway_link|trunk_link|construction|proposed|abandoned|raceway|bus_guideway|platform|elevator)$"]["foot"!~"^(no|private)$"]["access"!~"^(no|private)$"]["area"!="yes"]'
for i in 0 1 2 3; do
  for j in 0 1 2 3; do
    F="$OUT\\kobe_walk_${i}${j}.json"
    S=${LATS[$i]}; N=${LATS[$((i+1))]}; W=${LNGS[$j]}; E=${LNGS[$((j+1))]}
    Q="[out:json][timeout:240];way($S,$W,$N,$E)$FILTER;(._;>;);out skel qt;"
    for try in 1 2 3 4 5 6; do
      code=$(curl -sS -A "BeaconRoadGraphBuilder/0.1" --max-time 300 \
        --data-urlencode "data=$Q" -o "$F" -w "%{http_code}" \
        https://overpass-api.de/api/interpreter)
      if [ "$code" = "200" ]; then
        echo "tile $i$j ok ($(wc -c < "$F") bytes)"; break
      fi
      echo "tile $i$j try $try: HTTP $code（少し待ってからもう一度）"
      sleep $((try * 45))
    done
    sleep 15
  done
done
echo done
