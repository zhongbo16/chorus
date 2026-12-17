extends RefCounted
## 北岸 2.0, lane G: when she reads Cheng Yao's room screen and the 03:50 sea row is on it (roof.schedule_rows puts it
## there), Lu Yao says v2.schedule_add.yao_sea after the screen's own lines, once. Hook: interact.do_look.


static func look_steps(main, id: String) -> Array:
	if id != "room_screen" or main.predict == null or main.predict.said.has("yao_sea"):
		return []
	var SA: Dictionary = main.S.v2.schedule_add
	var lb = main.world.schedule_label
	if lb == null or str(lb.text).find(str(SA.sea)) < 0:
		return []
	main.predict.said["yao_sea"] = true
	return [["yao", str(SA.yao_sea)]]
