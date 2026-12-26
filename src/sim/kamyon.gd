class_name Kamyon
extends RefCounted
## Tahil kamyonu: giris kantari, dolum, cikis kantari.

enum Durum { GELIYOR, TARTI_BOS, DOLUMA, DOLUM, KANTARA, TARTI_DOLU, GIDIYOR }

var no := 0
var s := 0.0
var v := 0.0
var durum := Durum.GELIYOR
var t := 0.0
var agiz := -1          ## dolum agzi sirasi (0: uzak, 1: yakin)
var yuk := ""
var ton := 0.0
var kalite := 1.0
