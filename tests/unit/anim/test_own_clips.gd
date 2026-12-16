extends SceneTree
## O'zimizning O_ kliplar testi: kutubxona to'liq, faqat aylanish treklari (+tos), qo'llar peshtaxta ustida.
## Ishga tushirish: godot --headless --path . -s tests/unit/anim/test_own_clips.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const CLIPS := ["O_Salom", "O_GiveDoc", "O_TakeCard", "O_CardTap", "O_Finger", "O_Sign", "O_PhotoPose", "O_WaitBoard", "O_TicketLook",
	"O_Chordona", "O_ChoyQuy", "O_ChoyQuyC", "O_EatSpoon", "O_EatSpoonC", "O_NonSindir", "O_NonSindirC", "O_Choy", "O_ChoyC", "O_Fotiha", "O_FotihaC",
	"O_SalomKeksa", "O_QolBerish", "O_Chaqir", "O_Yoq", "O_Savdo",
	"O_QolIshqa", "O_PeshonaArt", "O_Kitob", "O_KitobSit", "O_SoyabonWalk", "O_SoyabonTur",
	"O_Muhr", "O_Tarozi", "O_Ziravor", "O_OshKapgir", "O_JavonOl", "O_KassagaQoy", "O_Tutqich", "O_Eskalator", "O_Kesish", "O_Supur", "O_KirYoy", "O_Yuvinish", "O_NonQuchoq", "O_Tandir", "O_Qassob", "O_GilamQoq", "O_Darvoza", "O_Patnis", "O_Suhbat", "O_AravaItar", "O_PoyabzalYech", "O_Chozilish", "O_BenzinQuy", "O_KapotQara", "O_OynaArt", "O_Hassa", "O_Nard", "O_NardC", "O_SomsaOl", "O_ChelakOl", "O_ChelakKot", "O_Gildirak", "O_Yonbosh", "O_Tepish", "O_YukOrt", "O_Velosiped", "O_Moped", "O_Rul", "O_Uzatma", "O_Kozgu", "O_Signal", "O_Tegish"]
const LOOPS := ["O_Sign", "O_PhotoPose", "O_WaitBoard", "O_Chordona", "O_EatSpoon", "O_EatSpoonC", "O_Choy", "O_ChoyC", "O_Chaqir", "O_QolIshqa", "O_Kitob", "O_KitobSit", "O_SoyabonWalk", "O_SoyabonTur",
	"O_Tarozi", "O_Ziravor", "O_OshKapgir", "O_Tutqich", "O_Eskalator", "O_Kesish", "O_Supur", "O_KirYoy", "O_Yuvinish", "O_NonQuchoq", "O_Tandir", "O_Qassob", "O_GilamQoq", "O_Patnis", "O_Suhbat", "O_AravaItar", "O_BenzinQuy", "O_KapotQara", "O_OynaArt", "O_Hassa", "O_Nard", "O_NardC", "O_SomsaOl", "O_ChelakKot", "O_Gildirak", "O_Yonbosh", "O_Velosiped", "O_Moped", "O_Kozgu", "O_Tegish"]
const TABLE_TOP := 0.75      # kafe stoli (interiors.gd _chair table y 0.78)
const XONTAXTA := 0.37       # so'ri yuzasidan xontaxta (city.gd choyxona)
const COUNTER_TOP := 1.145   # DXM peshtaxtasi (interiors.gd _build_dxm)

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

## Har o'lchov uchun yangi odam: bir kadrda ketma-ket seek eski pozani qaytaradi.
func hand_at(_p: Node3D, anim: String, t: float, bone := "hand_r") -> Vector3:
	var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	ap.playback_default_blend_time = 0.0
	ap.play(anim, 0.0)
	ap.seek(t, true)
	ap.advance(0.0)
	var sk: Skeleton3D = p.get_node("Armature/Skeleton3D")
	sk.force_update_all_bone_transforms()
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin

func _init() -> void:
	var lib: AnimationLibrary = load("res://assets/people/own_lib.res")
	check(lib != null, "own_lib.res yuklandi")
	for c in CLIPS:
		var a := lib.get_animation(c) if lib.has_animation(c) else null
		check(a != null and a.length > 0.5, "%s bor" % c)
		if a == null:
			continue
		var bad := 0
		for t in a.get_track_count():
			var ty := a.track_get_type(t)
			if not (ty == Animation.TYPE_ROTATION_3D or (ty == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":pelvis"))):
				bad += 1
		check(bad == 0, "%s: faqat aylanish (+tos) treklari" % c)
		check((a.loop_mode == Animation.LOOP_LINEAR) == (c in LOOPS), "%s: takrorlanish to'g'ri" % c)
	var p: Node3D = null
	var fin := hand_at(p, "O_Finger", 1.39)
	var tip := hand_at(p, "O_Finger", 1.39, "index_03_r")
	check(fin.y > COUNTER_TOP and fin.y < 1.45 and fin.z > 0.25, "barmoq izi: kaft peshtaxta ustida, oldinda %s" % fin)
	check(tip.y < fin.y - 0.06, "barmoq izi: ko'rsatkich pastga qaragan")
	var give := hand_at(p, "O_GiveDoc", 1.1)
	check(give.y > COUNTER_TOP and give.z > 0.35, "hujjat uzatish: qo'l peshtaxta ustidan oldinga %s" % give)
	var sig := hand_at(p, "O_Sign", 1.0)
	check(sig.y > COUNTER_TOP and sig.z > 0.2, "imzo: qo'l planshet ustida %s" % sig)
	var sal := hand_at(p, "O_Salom", 1.2)
	check(sal.z > 0.05 and sal.z < 0.25 and sal.y > 1.1 and absf(sal.x) < 0.2, "salom: kaft ko'krakda %s" % sal)
	var cho := hand_at(p, "O_Chordona", 1.0, "pelvis")
	check(cho.y < 0.25 and cho.y > 0.08, "chordona: tos so'ri yuzasiga yaqin %s" % cho)
	var knee := hand_at(p, "O_Chordona", 1.0, "calf_r")
	check(knee.x < -0.25 and knee.y < 0.2, "chordona: o'ng tizza yonga yoyilgan %s" % knee)
	var sp := hand_at(p, "O_EatSpoon", 0.0)
	check(sp.y > TABLE_TOP and sp.z > 0.25, "qoshiq: kaft stol ustida %s" % sp)
	var mo := hand_at(p, "O_EatSpoon", 1.45)
	check(mo.y > 0.98, "qoshiq: og'izga ko'tarildi %s" % mo)
	var spc := hand_at(p, "O_EatSpoonC", 0.0)
	check(spc.y > XONTAXTA and spc.y < XONTAXTA + 0.2, "qoshiq (chordona): xontaxta ustida %s" % spc)
	var fo := hand_at(p, "O_Fotiha", 4.9)
	var fh := hand_at(p, "O_Fotiha", 4.9, "Head")
	check(fo.y > fh.y - 0.12 and fo.z > fh.z, "fotiha: kaftlar yuz oldida %s" % fo)
	var hs := hand_at(p, "O_QolBerish", 1.3)
	check(hs.z > 0.3 and hs.y > 1.0 and hs.y < 1.25, "qo'l berish: qo'l oldinga cho'zilgan %s" % hs)
	var h1 := hand_at(p, "O_Salom", 1.3, "Head")
	var h2 := hand_at(p, "O_SalomKeksa", 1.7, "Head")
	check(h2.z > h1.z + 0.03, "keksaga ta'zim chuqurroq: bosh oldinda %.2f > %.2f" % [h2.z, h1.z])
	# soyabon: yurganda ham qo'l ko'krak oldida, gumbaz boshdan tepada (ANI 1205)
	for t in [0.0, 0.6]:
		var u := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
		root.add_child(u)
		var uap: AnimationPlayer = u.get_meta("ap")
		uap.playback_default_blend_time = 0.0
		uap.play("O_SoyabonWalk", 0.0)
		uap.seek(t, true)
		uap.advance(0.0)
		Humanoid.prop(u, "umbrella", true)
		var usk: Skeleton3D = u.get_node("Armature/Skeleton3D")
		usk.force_update_all_bone_transforms()
		var head := usk.get_bone_global_pose(usk.find_bone("Head")).origin
		var att: BoneAttachment3D = (u.get_meta("props") as Dictionary)["umbrella"]
		att.transform = usk.get_bone_global_pose(usk.find_bone("hand_r"))
		var canopy: Node3D = att.get_child(0).get_child(0)
		var cp: Vector3 = att.transform * (att.get_child(0) as Node3D).transform * canopy.position
		check(cp.y > head.y + 0.15 and Vector2(cp.x - head.x, cp.z - head.z).length() < 0.3,
			"soyabon %.1fs: gumbaz boshdan tepada %.2f > %.2f, yonga %.2f" % [t, cp.y, head.y, Vector2(cp.x - head.x, cp.z - head.z).length()])
		u.free()
	# muhr qog'ozga tegadi: musht stol ustida muhr balandligida (ANI 1215)
	var mh := hand_at(p, "O_Muhr", 1.55)
	check(mh.y > TABLE_TOP + 0.1 and mh.y < TABLE_TOP + 0.17 and mh.z > 0.3, "muhr stolga tegadi: bilak %.2f (stol %.2f)" % [mh.y, TABLE_TOP])
	# avtobus tutqichi boshdan tepada, javon yuqori tokchasi (ANI 1151, 1145)
	var th := hand_at(p, "O_Tutqich", 2.0)
	check(th.y > 1.75, "tutqich: qo'l tepada %.2f > 1.75" % th.y)
	var jh := hand_at(p, "O_JavonOl", 1.0)
	check(jh.y > 1.4 and jh.z > 0.38, "javon: qo'l yuqori tokchada y %.2f z %.2f" % [jh.y, jh.z])
	# kir arqoni (1.75) ga yetadi, yuz yuvishda kaftlar yuzga keladi (ANI 1161, 1157)
	var kh := hand_at(p, "O_KirYoy", 3.0)
	check(kh.y > 1.62, "kir yoyish: qo'l arqonda %.2f > 1.62" % kh.y)
	var yh := hand_at(p, "O_Yuvinish", 1.5)
	var yf := hand_at(p, "O_Yuvinish", 1.5, "Head")
	check(yh.distance_to(yf) < 0.3, "yuz yuvish: kaft yuzga yaqin %.2f m" % yh.distance_to(yf))
	# qassob chopqisi to'nkaga tushadi, ofitsiant patnisi yelka balandida (ANI 1194, 1217)
	var qa := hand_at(p, "O_Qassob", 0.1)
	var qb := hand_at(p, "O_Qassob", 0.85)
	check(qa.y - qb.y > 0.3 and qb.y < 1.08, "qassob: zarba %.2f -> %.2f" % [qa.y, qb.y])
	var ph := hand_at(p, "O_Patnis", 0.6)
	check(ph.y > 1.3 and ph.z > 0.22, "patnis: kaft yelka balandida y %.2f z %.2f" % [ph.y, ph.z])
	# poyabzal yechishda o'ng oyoq ko'tariladi, aravada qo'llar dasta balandida (ANI 1156, 1163)
	var f0 := hand_at(p, "O_PoyabzalYech", 0.0, "foot_r")
	var f1 := hand_at(p, "O_PoyabzalYech", 1.4, "foot_r")
	check(f1.y - f0.y > 0.01, "poyabzal: o'ng tovon ko'tariladi %.3f -> %.3f" % [f0.y, f1.y])
	var ah := hand_at(p, "O_AravaItar", 0.6)
	check(absf(ah.y - 1.04) < 0.04 and ah.z > 0.29, "arava: qo'l dastada y %.2f z %.2f" % [ah.y, ah.z])
	# uyg'onib cho'zilganda qo'llar boshdan tepada, hassa yerga yetadigan balandlikda (ANI 1158, 1202)
	var ch := hand_at(p, "O_Chozilish", 1.8)
	check(ch.y > 1.75, "cho'zilish: qo'l tepada %.2f > 1.75" % ch.y)
	var hh := hand_at(p, "O_Hassa", 0.3)
	check(absf(hh.y - 0.93) < 0.04, "hassa: musht %.2f (hassa 0.93 m)" % hh.y)
	# yetish yordami: oldinda-pastdagi nishonga gavda egilib qo'l yetadi (ANI 1222; avval 0.12 m yetmasdi)
	var ql := hand_at(p, "O_Qassob", 0.0, "hand_l")
	check(ql.distance_to(Vector3(0.1, 0.97, 0.42)) < 0.04, "qassob: chap qo'l to'nkada %s" % ql)
	# g'ildirak gaykasi, ariqdan chelak, tandirdan somsa (ANI 1209, 1198, 1192)
	var gw := hand_at(p, "O_Gildirak", 1.2)
	check(gw.distance_to(Vector3(-0.255, 0.414, 0.36)) < 0.04, "g'ildirak: kalit dastasi pastda %s" % gw)
	var cb := hand_at(p, "O_ChelakOl", 1.5)
	check(cb.y < 0.47 and cb.z > 0.38, "chelak: qo'l ariqqa tushadi y %.2f z %.2f" % [cb.y, cb.z])
	var sm := hand_at(p, "O_SomsaOl", 1.5)
	check(sm.z > 0.43, "somsa: qo'l tandir og'zida z %.2f" % sm.z)
	# yonboshlash, to'p tepish, quti ortish (ANI 1189, 1176, 1212)
	var yl := hand_at(p, "O_Yonbosh", 2.0, "hand_l")
	check(yl.y < 0.2 and yl.x > 0.35, "yonbosh: chap kaft yostiqda %s" % yl)
	var kf := hand_at(p, "O_Tepish", 0.8, "foot_r")
	check(kf.z > 0.35 and kf.y > 0.3, "tepish: o'ng oyoq oldinga siltanadi %s" % kf)
	var yb := hand_at(p, "O_YukOrt", 2.0)
	check(yb.z > 0.42 and absf(yb.y - 1.0) < 0.05, "yuk: quti aravaga qo'yiladi y %.2f z %.2f" % [yb.y, yb.z])
	# velosiped: oyoq pedal aylanasida (pastki nuqta 0.13), qo'l rulda; moped: oyoq taxtada (ANI 1177, 1178)
	var pb := hand_at(p, "O_Velosiped", 0.75, "foot_r")
	check(absf(pb.y - 0.13) < 0.04 and absf(pb.z - 0.2) < 0.04, "velosiped: pedal pastda %s" % pb)
	var pt := hand_at(p, "O_Velosiped", 0.25, "foot_r")
	check(absf(pt.y - 0.47) < 0.04, "velosiped: pedal tepada %s" % pt)
	var vh := hand_at(p, "O_Velosiped", 0.5)
	check(vh.distance_to(Vector3(-0.25, 1.04, 0.47)) < 0.04, "velosiped: qo'l rulda %s" % vh)
	var mf := hand_at(p, "O_Moped", 1.0, "foot_l")
	check(absf(mf.y - 0.3) < 0.04, "moped: oyoq taxtada %s" % mf)
	# rul: tekis holatda qo'llar soat 10 va 2 da, rul markazidan 0.19 m (ANI 1150)
	var wc := Vector3(0, 0.89, 0.39)
	var rr := hand_at(p, "O_Rul", 1.0)
	var rl := hand_at(p, "O_Rul", 1.0, "hand_l")
	check(absf(rr.distance_to(wc) - 0.19) < 0.04 and absf(rl.distance_to(wc) - 0.19) < 0.04 and rr.x < -0.1 and rl.x > 0.1, "rul: qo'llar rul halqasida %s %s" % [rr, rl])
	var r0 := hand_at(p, "O_Rul", 0.0)
	check(r0.x > rr.x + 0.1, "rul: chapga burilganda o'ng qo'l chapga ketadi %.2f > %.2f" % [r0.x, rr.x])
	var gs := hand_at(p, "O_Uzatma", 0.6)
	check(gs.y < 0.76 and gs.x < -0.22, "uzatma: o'ng qo'l richagda %s" % gs)
	# uzun oyoqli odamda o'z yurish kliplarimiz ham sekinroq o'ynaydi, oyoq sirpanmaydi (ANI 1219)
	var tall := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	root.add_child(tall)
	tall.set_meta("stride", 1.25)
	Humanoid.play(tall, "O_Hassa")
	var sc: float = (tall.get_meta("ap") as AnimationPlayer).speed_scale
	check(absf(sc - 0.8) < 0.01, "stride: hassa klipi 1/1.25 tezlikda %.3f" % sc)
	tall.queue_free()
	print("RESULT fails=%d" % fails)
	quit()
