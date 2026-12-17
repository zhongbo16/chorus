# North shore 2.0, step C, lane F: where Cheng Yao stands on the rehearsal hall roof before she first enters the hall.
# exec'd by gen_layout_ch8.py after gen_v2_listen.py (shares its globals). The unlit north edge of the hall roof, facing
# the sea; he walks from there to the caged ladder's top (the only way down) and is at the podium from then on.
#   cheng_roof        his face (the talk anchor)        cheng_roof_floor  his feet
#   cheng_roof_sea    the point he looks at (north)     cheng_roof_stair  where he leaves the roof (the ladder top)

ROOF_X = LOFT_DOOR_X - 7.5
ROOF_Z = H_Z1 + 1.6
anchor("cheng_roof", (ROOF_X, HR_Y + 1.6, ROOF_Z))
anchor("cheng_roof_floor", (ROOF_X, HR_Y, ROOF_Z))
anchor("cheng_roof_sea", (ROOF_X, HR_Y + 1.2, H_Z1 - 40.0))
anchor("cheng_roof_stair", (HALL_ROOF_HOLE[0], HR_Y, HALL_ROOF_HOLE[1] - 1.4))
