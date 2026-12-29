extends Node3D
## The same view in two versions, for the before/after page (python dev/beside.py <old commit> <folder> [view,view]).
## This file is copied into the old version, so it may only use what both have; the rest is asked for first.
## View: camera from, looking at (x,y,z; "=": y is absolute, otherwise above the ground), hour, field of view,
##   people: [who, dress, clip, face, at, yaw] or [who, dress, mark of build.gd]
##   "say": [who, words, seconds in] / "react": [who, name]
const F := 9.0
const VIEWS := {
	"pool": {"cam": "2.3,=10.7,8.5", "to": "-6,=9.7,9.6", "hour": 14.0, "fov": 60, "marks": "party", "six": true},
	"beach": {"cam": "30.6,1.5,75.5", "to": "30.5,0.7,67", "hour": 13.5, "fov": 62, "marks": "towel", "six": true},
	"lagoon": {"cam": "-52,1.8,-66", "to": "-63,2,-84", "hour": 12.5, "fov": 60, "people": [["scarlett", "swim", "lagoon_sun"]]},
	"terrace": {"cam": "-16,=11.2,4.5", "to": "6,=8.6,16", "hour": 11.0, "fov": 72},
	"shore": {"cam": "20,1.7,74", "to": "-30,2,72", "hour": 12.0, "fov": 72},
	"villa": {"cam": "-18,2,46", "to": "0,=10,0", "hour": 10.0, "fov": 60},
	"stand": {"cam": "3.4,=10.35,13.2", "to": "3.4,=9.85,6", "hour": 17.0, "fov": 40, "row": true, "deck": true},
	"suits": {"cam": "3.4,1.3,79.2", "to": "3.4,0.85,73", "hour": 9.0, "fov": 34, "row": true, "sand": true, "dress": "swim"},
	"suits_back": {"cam": "3.4,1.3,79.2", "to": "3.4,0.85,73", "hour": 9.0, "fov": 34, "row": true, "sand": true, "dress": "swim", "turn": 160.0},
	"s_marisol": {"people": [["marisol", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_marisol_back": {"people": [["marisol", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"s_freya": {"people": [["freya", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_freya_back": {"people": [["freya", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"s_scarlett": {"people": [["scarlett", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_scarlett_back": {"people": [["scarlett", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"s_naomi": {"people": [["naomi", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_naomi_back": {"people": [["naomi", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"s_isadora": {"people": [["isadora", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_isadora_back": {"people": [["isadora", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"s_bianca": {"people": [["bianca", "swim", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,1.1,72", "hour": 10.0, "fov": 27},
	"s_bianca_back": {"people": [["bianca", "swim", "hip-easy", "smile"]], "cam": "7.0,1.3,69.2", "to": "6,1.05,72", "hour": 15.5, "fov": 27},
	"q_isadora_knees": {"people": [["isadora", "swim", "hug-knees", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"q_isadora_lean": {"people": [["isadora", "swim", "lean-hands", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"q_bianca_knees": {"people": [["bianca", "swim", "hug-knees", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"q_bianca_lean": {"people": [["bianca", "swim", "lean-hands", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"q_marisol_knees": {"people": [["marisol", "swim", "hug-knees", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"q_marisol_lean": {"people": [["marisol", "swim", "lean-hands", "smile", "6,0,72", 90]], "cam": "6.7,0.75,75.3", "to": "5.8,0.44,72", "hour": 10.0, "fov": 19},
	"b_day": {"people": [["bianca", "day", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,0.95,72", "hour": 10.0, "fov": 34},
	"b_eve": {"people": [["bianca", "eve", "hip-easy", "smile"]], "cam": "5.2,1.3,74.9", "to": "6,0.95,72", "hour": 10.0, "fov": 34},
	"speak": {"people": [["bianca", "day", "idle-foldarms", "grin"]], "hour": 10.0, "fov": 17, "close": "bianca", "say": 1.0},
	"speak2": {"people": [["isadora", "eve", "idle-foldarms", "smile"]], "hour": 18.0, "fov": 17, "close": "isadora", "say": 1.6},
	"flutter": {"people": [["freya", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "freya", "react": "flutter"},
	"amused": {"people": [["marisol", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "marisol", "react": "amused"},
	# the whole island, 26 December: i_ places, p_ poses
	"i_bar": {"cam": "-33,=4.2,67.5", "to": "-39,=3.6,60", "hour": 13.0, "fov": 65},
	"i_bar_n": {"cam": "-33,=4.2,67.5", "to": "-39,=3.6,60", "hour": 20.6, "fov": 65},
	"i_fire": {"cam": "18.5,1.7,75", "to": "13.6,0.3,70", "hour": 20.6, "fov": 65},
	"i_dock": {"cam": "-76.4,=2.8,113", "to": "-79,=1.4,124", "hour": 12.0, "fov": 68},
	"i_walk": {"cam": "-78.3,=2.8,79", "to": "-77.6,=1.5,95", "hour": 17.5, "fov": 65},
	"i_gaz": {"cam": "51,1.7,-25", "to": "58,1.6,-30.5", "hour": 20.7, "fov": 65},
	"i_light": {"cam": "127.5,1.7,-86", "to": "122,1.6,-91", "hour": 12.0, "fov": 65},
	"i_lab": {"cam": "-105.5,1.7,34", "to": "-110,2.2,32.6", "hour": 10.0, "fov": 65},
	"i_labin": {"cam": "-111.2,=5.3,35.6", "to": "-114,=4.7,30.6", "hour": 10.0, "fov": 75},
	"i_surf": {"cam": "57.5,1.7,69", "to": "62.6,1.9,62", "hour": 12.0, "fov": 65},
	"i_surf_n": {"cam": "57.5,1.7,69", "to": "62.6,1.9,62", "hour": 20.7, "fov": 65},
	"i_cove": {"cam": "-111,1.7,-109", "to": "-115.5,0.4,-115", "hour": 14.0, "fov": 65},
	"i_lagoon": {"cam": "-50,1.6,-61", "to": "-60,=9.5,-72", "hour": 13.0, "fov": 65},
	"i_lily": {"cam": "-77,=11.2,-65", "to": "-71,=9.4,-72", "hour": 13.0, "fov": 65},
	"i_falls_n": {"cam": "-56,1.6,-61", "to": "-63,=11.5,-88", "hour": 20.6, "fov": 70},
	"i_pool2": {"cam": "2,=11.2,18.4", "to": "-4,=8.6,10", "hour": 15.0, "fov": 70},
	"i_terr": {"cam": "-9,=10.8,14", "to": "3,=10.2,4", "hour": 21.0, "fov": 60},
	"i_kit": {"cam": "8.2,=10.8,-4.0", "to": "12,=10.4,-8", "hour": 21.0, "fov": 60},
	"i_sofa": {"cam": "-0.6,=10.2,-3.3", "to": "-1.0,=9.4,-5.4", "hour": 12.0, "fov": 55},
	"p_rim": {"people": [["marisol", "swim", "pool_rim"]], "cam": "1.88,=9.76,9.79", "to": "-1.00,=9.43,9.02", "hour": 12.0, "fov": 50},
	"p_sun": {"people": [["scarlett", "swim", "pool_sun0"]], "cam": "-7.13,=10.28,8.15", "to": "-10.00,=9.89,7.38", "hour": 12.0, "fov": 50},
	"p_fire": {"people": [["naomi", "day", "fire2"]], "cam": "11.97,=2.23,68.56", "to": "11.89,=1.90,71.54", "hour": 17.0, "fov": 50},
	"p_dock": {"people": [["freya", "day", "dock_sit"]], "cam": "-75.20,=0.99,126.98", "to": "-77.00,=0.73,124.59", "hour": 12.0, "fov": 50},
	"p_guitar": {"people": [["scarlett", "day", "guitar_room"]], "cam": "-8.93,=10.25,-3.91", "to": "-9.70,=9.96,-1.03", "hour": 14.0, "fov": 50},
	"p_piano": {"people": [["naomi", "day", "piano"]], "cam": "-9.97,=10.00,-2.69", "to": "-12.77,=9.60,-1.67", "hour": 14.0, "fov": 50},
	"p_sofa": {"people": [["freya", "day", "sofa"]], "cam": "1.12,=10.00,-4.71", "to": "-1.31,=9.54,-6.41", "hour": 12.0, "fov": 50},
	"p_desk": {"people": [["isadora", "day", "desk"]], "cam": "-9.53,=10.20,-8.90", "to": "-12.08,=9.65,-10.37", "hour": 12.0, "fov": 50},
	"p_steps": {"people": [["isadora", "swim", "pool_steps"]], "cam": "2.90,=9.83,13.00", "to": "4.33,=8.95,10.51", "hour": 14.0, "fov": 50},
	"p_bar": {"cam": "-35.6,=4.3,62.6", "to": "-38.3,=3.5,60.6", "hour": 12.0, "fov": 50, "people": [["bianca", "day", "bar"]]},
	"p_kit": {"cam": "8.2,=10.3,-8.3", "to": "11,=9.8,-7.8", "hour": 12.0, "fov": 50, "people": [["bianca", "day", "kitchen"]]},
	# details, 26 December: d_ things, f_ faces
	"d_kit": {"cam": "7.8,=10.9,-3.2", "to": "13,=10,-8", "hour": 12.0, "fov": 70},
	"d_kit_n": {"cam": "7.8,=10.9,-3.2", "to": "13,=10,-8", "hour": 21.0, "fov": 70},
	"d_shelf": {"cam": "13.7,=10.5,-8.2", "to": "16,=10.3,-8.3", "hour": 12.0, "fov": 65},
	"d_din": {"cam": "9.2,=10.5,0.6", "to": "11.5,=9.8,-1.8", "hour": 12.0, "fov": 55},
	"d_cof": {"cam": "0.6,=10.3,-2.8", "to": "-1.2,=9.4,-4.8", "hour": 12.0, "fov": 50},
	"d_guitar": {"people": [["scarlett", "day", "guitar_room"]], "cam": "-8.93,=10.25,-3.4", "to": "-9.70,=9.96,-1.03", "hour": 14.0, "fov": 40},
	"d_cliff": {"cam": "-50,3,-68", "to": "-66,8,-95", "hour": 12.0, "fov": 60},
	"d_wall": {"cam": "-26,=10.5,-2", "to": "-16,=11,-3", "hour": 15.0, "fov": 70},
	"d_lawn": {"cam": "0,20,50", "to": "0,0,22", "hour": 10.0, "fov": 70},
	"d_sand": {"cam": "30,14,90", "to": "0,0,68", "hour": 9.0, "fov": 70},
	"f_marisol_laugh": {"people": [["marisol", "day", "idle-foldarms", "laugh"]], "hour": 10.0, "fov": 17, "close": "marisol"},
	"f_marisol_cross": {"people": [["marisol", "day", "idle-foldarms", "cross"]], "hour": 10.0, "fov": 17, "close": "marisol"},
	"f_freya_sad": {"people": [["freya", "day", "idle-foldarms", "sad"]], "hour": 10.0, "fov": 17, "close": "freya"},
	"f_freya_shy": {"people": [["freya", "day", "idle-foldarms", "shy"]], "hour": 10.0, "fov": 17, "close": "freya"},
	"f_scarlett_calm": {"people": [["scarlett", "day", "idle-foldarms", "calm"]], "hour": 10.0, "fov": 17, "close": "scarlett"},
	"f_naomi_smile": {"people": [["naomi", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "naomi"},
	"f_isadora_flirt": {"people": [["isadora", "day", "idle-foldarms", "flirt"]], "hour": 10.0, "fov": 17, "close": "isadora"},
	"f_bianca_grin": {"people": [["bianca", "day", "idle-foldarms", "grin"]], "hour": 10.0, "fov": 17, "close": "bianca"},
	"f_speak": {"people": [["freya", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 17, "close": "freya", "say": 1.0},
	# hair, 26 December: h_
	"h_bianca": {"people": [["bianca", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 21, "close": "bianca"},
	"h_isadora": {"people": [["isadora", "eve", "idle-foldarms", "smile"]], "hour": 18.0, "fov": 21, "close": "isadora"},
	"h_isadora_noon": {"people": [["isadora", "day", "idle-foldarms", "flirt"]], "hour": 10.0, "fov": 21, "close": "isadora"},
	"h_marisol": {"people": [["marisol", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 21, "close": "marisol"},
	"h_freya": {"people": [["freya", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 21, "close": "freya"},
	"h_scarlett": {"people": [["scarlett", "day", "idle-foldarms", "smirk"]], "hour": 10.0, "fov": 21, "close": "scarlett"},
	"h_naomi": {"people": [["naomi", "day", "idle-foldarms", "smile"]], "hour": 10.0, "fov": 21, "close": "naomi"},
	# animations made from words, 27 December: m_
	# (--film: each as pictures at 30 a second, for "film" seconds; run with engine:--fixed-fps engine:30)
	"m_walk_isadora": {"walk": "isadora", "film": 5.0},
	"m_walk_bianca": {"walk": "bianca", "film": 5.0},
	"m_walk_scarlett": {"walk": "scarlett", "film": 5.0},
	"m_walk_naomi": {"walk": "naomi", "film": 5.0, "back": true},
	"m_walk_freya": {"walk": "freya", "film": 5.0, "back": true},
	"m_walk_marisol": {"walk": "marisol", "film": 5.0, "back": true},
	"m_swim_marisol": {"walk": "marisol", "dress": "swim", "film": 5.0},
	"m_swim_scarlett": {"walk": "scarlett", "dress": "swim", "film": 5.0, "back": true},
	"m_swim_naomi": {"walk": "naomi", "dress": "swim", "film": 5.0},
	"m_day_isadora": {"walk": "isadora", "film": 5.0},
	"m_eve_bianca": {"walk": "bianca", "dress": "eve", "film": 5.0},
	"m_behind": {"stands": ["marisol", "hip-behind"], "film": 6.5},
	"m_clasp": {"stands": ["freya", "hip-clasp"], "film": 6.5},
	"m_stand": {"stands": ["isadora", "hip-stand"], "film": 6.5},
	"m_easy": {"stands": ["naomi", "hip-easy"], "film": 6.5},
	"m_elbow": {"stands": ["freya", "hip-elbow"], "film": 6.5},
	"m_hair": {"stands": ["naomi", "hip-easy"], "act": "hair", "film": 5.0},
	"m_side": {"people": [["naomi", "swim", "towel3"]], "mark": "towel3", "side": 30, "up": 0.8, "film": 6.5},
	"m_front": {"people": [["bianca", "swim", "towel5"]], "mark": "towel5", "side": 50, "up": 0.6, "film": 6.0},
	"m_back": {"people": [["marisol", "swim", "towel2"]], "mark": "towel2", "side": 60, "up": 0.9, "film": 6.5},
	"m_hug": {"people": [["freya", "swim", "towel1"]], "mark": "towel1", "side": 50, "up": 0.6, "film": 6.5},
	"m_lean": {"people": [["freya", "swim", "pool_towel"]], "mark": "pool_towel", "side": 60, "up": 0.6, "film": 6.0},
	"m_recline": {"people": [["scarlett", "swim", "pool_sun0"]], "mark": "pool_sun0", "side": 60, "up": 0.7, "film": 6.5},
	"m_rim": {"people": [["marisol", "swim", "pool_rim"]], "mark": "pool_rim", "side": 60, "up": 0.5, "film": 6.0},
	"m_edge": {"people": [["bianca", "swim", "pool_arms"]], "mark": "pool_arms", "side": 112, "up": 0.75, "film": 6.0},
	"m_float": {"people": [["isadora", "swim", "pool_float"]], "mark": "pool_float", "side": 60, "up": 1.4, "film": 7.0},
	"m_wade": {"people": [["scarlett", "swim", "pool_steps"]], "mark": "pool_steps", "side": 28, "up": 0.7, "mid": 0.95, "far": 3.6, "film": 6.0},
	"m_lotion": {"people": [["isadora", "swim", "pool_stand2"]], "mark": "pool_stand2", "side": 28, "up": 0.4, "mid": 0.9, "far": 3.8, "film": 6.0},
	"m_piano": {"people": [["naomi", "day", "piano"]], "mark": "piano", "side": -115, "up": 0.9, "mid": 0.7, "film": 6.5},
	# new places and a lived-in villa, 28 December: n_ places, r_ rooms (n_in, n_sup, n_rim, n_orch: only the new version has them)
	"n_cliff": {"cam": "127,1.65,9", "to": "146,=14.0,8", "hour": 18.0, "fov": 70},
	"n_red": {"cam": "5.5,1.65,-63.5", "to": "3.8,=15.2,-73", "hour": 10.0, "fov": 60, "red": 7},
	"n_red_n": {"cam": "7.5,1.65,-64", "to": "3.8,=15.4,-73", "hour": 21.0, "fov": 60, "red": 7},
	"n_shut": {"cam": "5.5,1.65,-63.5", "to": "3.8,=15.2,-73", "hour": 10.0, "fov": 60, "red": 0},
	"n_in": {"cam": "6.8,=15.7,-73.2", "to": "1.5,=14.9,-77", "hour": 11.0, "fov": 80, "red": 7},
	"n_sup": {"cam": "0.8,=15.7,-74.5", "to": "6.6,=14.9,-76.5", "hour": 20.0, "fov": 80, "red": 7},
	"n_spring": {"cam": "-111.6,1.9,-34", "to": "-121,0.0,-37", "hour": 19.2, "fov": 60},
	"n_rim": {"people": [["marisol", "swim", "spring_rim"]], "mark": "spring_rim", "hour": 19.3, "fov": 50, "side": 30, "far": 2.6, "mid": 0.4, "up": 0.5},
	"n_orch": {"people": [["freya", "day", "orchard"]], "mark": "orchard", "hour": 11.0, "fov": 60, "side": 20, "far": 3.0, "mid": 1.0, "up": 0.35},
	"n_garden": {"cam": "37.6,1.9,-18.6", "to": "42.6,0.6,-11.5", "hour": 16.0, "fov": 60},
	"n_boat": {"cam": "89,1.7,69", "to": "97,0.6,75.5", "hour": 17.5, "fov": 60},
	"n_boat_n": {"cam": "88.5,1.6,72", "to": "96,0.5,74", "hour": 21.0, "fov": 60},
	"n_tower": {"cam": "57,1.7,86", "to": "51,2.2,78", "hour": 12.0, "fov": 60},
	"n_nets": {"cam": "-52,1.8,76", "to": "-60,0.6,72.5", "hour": 9.0, "fov": 60},
	"n_swing": {"cam": "-17.5,1.6,74", "to": "-21,0.8,70.4", "hour": 18.5, "fov": 60},
	"n_deck": {"cam": "-77.6,1.7,-68", "to": "-70,0.4,-72", "hour": 21.0, "fov": 60},
	"n_sign": {"cam": "5.5,1.6,-29.5", "to": "2.6,1.6,-32.6", "hour": 11.0, "fov": 60},
	"n_porch": {"cam": "-14,1.8,-20", "to": "0,=9.8,-14", "hour": 10.0, "fov": 70},
	"n_shade": {"cam": "8.0,1.6,-19.6", "to": "12,=9.6,-24", "hour": 15.0, "fov": 65},
	"n_lawyer": {"cam": "-33.4,2.0,63.2", "to": "-34.65,=4.0,60.95", "hour": 17.0, "fov": 40},
	# real grass and small bikinis, 28 December: g_
	"g_lawn": {"cam": "-9,1.6,41", "to": "2,=9.6,14", "hour": 9.5, "fov": 65},
	"g_near": {"cam": "-14,0.55,33", "to": "-6,0.1,27", "hour": 16.5, "fov": 55},
	"g_down": {"cam": "-12,1.65,34", "to": "-10.6,0.0,32.4", "hour": 10.0, "fov": 60},
	"g_gaz": {"cam": "47.5,1.6,-21", "to": "58,1.8,-31", "hour": 16.5, "fov": 62},
	"g_gaz_n": {"cam": "47.5,1.6,-21", "to": "58,1.8,-31", "hour": 20.7, "fov": 62},
	"g_path": {"cam": "-13,1.5,-24", "to": "4,0.4,-26", "hour": 10.0, "fov": 65},
	"r_living": {"cam": "-5.4,=10.65,-2.4", "to": "6,=9.6,-6", "hour": 14.0, "fov": 78},
	"r_chess": {"cam": "3.0,=10.5,-2.9", "to": "4.6,=9.6,-0.4", "hour": 14.0, "fov": 70},
	"r_music": {"cam": "-14.6,=10.65,1.0", "to": "-8,=9.6,-4", "hour": 15.0, "fov": 78},
	"r_library": {"cam": "-7.7,=10.65,-11.0", "to": "-14,=9.7,-8", "hour": 15.0, "fov": 78},
	"r_bed": {"cam": "11.8,=14.4,-6.6", "to": "4,=13.6,-3", "hour": 15.0, "fov": 78},
	"r_studio": {"cam": "-6.8,=14.4,-2.4", "to": "2,=13.6,-7.6", "hour": 15.0, "fov": 78},
	"r_balcony": {"cam": "8.6,=14.4,0.6", "to": "13,=13.6,0.4", "hour": 18.0, "fov": 70},
	# the map, 29 December: x_ what overlapped, hovered or flickered
	"x_wall": {"cam": "111.4,1.5,-83.5", "to": "113.4,0.3,-85.8", "hour": 11.0, "fov": 55},
	"x_boat": {"cam": "121.5,2.6,-104.5", "to": "130,0.8,-96.5", "hour": 11.0, "fov": 75},
	"x_yard": {"cam": "6.5,1.7,-66.5", "to": "9.8,0.4,-69.2", "hour": 11.0, "fov": 60},
	"x_lagoon": {"cam": "-64,=10.9,-73", "to": "-73,=9.5,-71.6", "hour": 12.0, "fov": 65},
	"x_lily": {"cam": "-56,=10.7,-70.5", "to": "-51,=9.5,-74.5", "hour": 12.0, "fov": 65},
	"x_stack": {"cam": "-150,=9,-50", "to": "-176,=3,-60", "hour": 11.0, "fov": 60},
	"x_drift": {"cam": "24.5,1.3,81.5", "to": "22,0.1,79", "hour": 11.0, "fov": 45},
	"x_bench": {"cam": "45.6,1.6,-84.0", "to": "51.5,0.6,-80.6", "hour": 11.0, "fov": 70},
	"x_kitchen": {"cam": "10.5,=10.7,-5.6", "to": "11.3,=10.6,-12", "hour": 11.0, "fov": 80},
	"x_porch": {"cam": "-0.6,=10.8,-19.6", "to": "2.0,=9.1,-14.8", "hour": 11.0, "fov": 65},
	"x_bath": {"cam": "12.7,=14.4,-9.6", "to": "10.3,=13.9,-10.1", "hour": 11.0, "fov": 65},
	"x_piano": {"cam": "-9.4,=10.9,-0.8", "to": "-11.7,=9.6,-3.2", "hour": 11.0, "fov": 72},
	"x_deck": {"cam": "-70.2,=12.0,-69.8", "to": "-71.7,=10.5,-71.6", "hour": 12.0, "fov": 65},
	"x_door": {"cam": "112,1.7,-103", "to": "119,=22.6,-94", "hour": 11.0, "fov": 60},
	"x_lantern": {"cam": "0.8,=9.9,-15.0", "to": "-1.1,=9.2,-13.0", "hour": 11.0, "fov": 40},
	"x_slope": {"cam": "136,3.5,16", "to": "129,0.3,9", "hour": 11.0, "fov": 65},
	"r_lab": {"cam": "-111.4,1.7,36", "to": "-115.5,1.4,30", "hour": 14.0, "fov": 80},
}
const IDS := ["marisol", "freya", "scarlett", "naomi", "isadora", "bianca"]
var w: World

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var out: String = a["out"]
	DirAccess.make_dir_recursive_absolute(out)
	w = World.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.far = 4000
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	await w.build()
	for n in VIEWS:
		if a.has("only") and n not in (a["only"] as String).split(","):
			continue
		if VIEWS[n].has("film"):
			if a.has("film"):
				await _film(n, VIEWS[n], cam, out)
			continue
		if not a.has("film"):
			await _shoot(n, VIEWS[n], cam, out)
	get_tree().quit()

## A film: she walks along the beach as in the game, stands there, or is at a place of her own.
func _film(n: String, v: Dictionary, cam: Camera3D, out: String) -> void:
	seed(7)
	w.set_storm(0, true)
	w.set_hour(v.get("hour", 9.0 if v.has("walk") or v.has("stands") else 12.0))
	cam.fov = v.get("fov", 34.0 if not v.has("mark") else 42.0)
	var q: Array = [v["walk"], v.get("dress", "day")] if v.has("walk") else ([v["stands"][0], "day"] if v.has("stands") else v["people"][0])
	var p = Woman.make(q[0], q[1])
	add_child(p)
	p.close = true
	p.face = "smile"
	var beach := Vector3(3, w.height(3, 72), 72)
	if v.has("mark"):
		var k: Dictionary = Build.marks[v["mark"]]
		p.jump_to(k["at"], k["yaw"], k["clip"])
		p.down = k.get("down", 0.0)
		var t: Vector3 = k["at"] + Vector3(0, v.get("mid", 0.35), 0)
		cam.position = t + Basis(Vector3.UP, k["yaw"] + deg_to_rad(v["side"])) * Vector3(0, v["up"], -v.get("far", 2.7))
		cam.look_at(t)
	elif v.has("walk"):
		p.jump_to(beach, PI / 2.0, "")
		var path: Array[Vector3] = [Vector3(-40, w.height(-40, 72), 72)]
		p.go(path)
	else:
		p.jump_to(beach, PI, v["stands"][1])
		cam.position = beach + Vector3(0.9, 1.25, 3.5)
		cam.look_at(beach + Vector3(0, 0.88, 0))
	DirAccess.make_dir_recursive_absolute(out + "/" + n)
	var eye := Vector3.INF
	for f in 60 + int(float(v["film"]) * 30):
		if f == 70 and v.has("act"):
			p.act(v["act"], {"only": Woman.UPPER, "in": 0.5, "out": 0.6, "weight": 0.95})
		await get_tree().process_frame
		if v.has("walk"):
			var way: float = 1.0 if v.get("back", false) else -1.0
			eye = p.global_position if eye == Vector3.INF else Vector3(p.global_position.x, lerpf(eye.y, p.global_position.y, 0.1), p.global_position.z)
			cam.global_position = eye + Vector3(way * 3.5, 1.2, 0.8)
			cam.look_at(eye + Vector3(0, 0.88, 0))
		if f >= 60:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s/%04d.jpg" % [out, n, f - 60], 0.95)
	p.queue_free()
	await get_tree().process_frame

func _shoot(n: String, v: Dictionary, cam: Camera3D, out: String) -> void:
	seed(7)
	w.set_storm(0, true)
	w.set_hour(v["hour"])
	cam.fov = v["fov"]
	if v.has("red") and "nooks" in w:        # the old house after so many of its jobs (7: all done)
		var jobs := ["red_marisol", "red_freya", "red_isadora", "red_naomi", "red_scarlett", "red_bianca", "red_all"]
		for i in 7:
			Game.s["flags"].erase(jobs[i])
			if i < int(v["red"]):
				Game.s["flags"][jobs[i]] = true
		w.get("nooks").refresh()
	if v.has("mark"):
		if not Build.marks.has(v["mark"]):
			return
		var k: Dictionary = Build.marks[v["mark"]]
		var t: Vector3 = k["at"] + Vector3(0, v["mid"], 0)
		cam.position = t + Basis(Vector3.UP, k["yaw"] + deg_to_rad(v["side"])) * Vector3(0, v["up"], -v["far"])
		cam.look_at(t)
	if v.has("cam"):
		cam.position = _at(v["cam"])
		cam.look_at(_at(v["to"]))
	var who := []
	var list: Array = v.get("people", [])
	if v.get("six", false):
		list = []
		for i in 6:
			list.append([IDS[i], "swim", v["marks"] + str(i)])
	if v.get("row", false):
		list = []
		for i in 6:
			list.append([IDS[i], v.get("dress", "day"), "idle-subtle", "smile", Vector3(1.0 + i * 0.95, w.height(1.0 + i * 0.95, 73), 73) if v.has("sand") else Vector3(1.0 + i * 0.95, F, 7.9), 180.0 + (2.5 - i) * -7.0 + v.get("turn", 0.0)])
	for q: Array in list:
		var pos := Vector3(6, w.height(6, 72), 72)
		var yaw := PI + 0.25
		var clip: String = q[2]
		if q.size() < 4:
			if not Build.marks.has(q[2]) or q[2] in ["party0", "towel0"] and Build.marks[q[2]].get("wear", "") != "swim":      # that place didn't exist yet: nobody is there
				continue
			var k: Dictionary = Build.marks[q[2]]
			pos = k["at"]
			yaw = k["yaw"]
			clip = k["clip"]
		elif q.size() > 4:
			pos = _at(q[4]) if q[4] is String else q[4]
			yaw = deg_to_rad(q[5])
		var p = Woman.make(q[0], q[1])
		add_child(p)
		p.close = true
		p.jump_to(pos, yaw, clip)
		if "down" in p and q.size() < 4:
			p.set("down", Build.marks[q[2]].get("down", 0.0))
		p.face = q[3] if q.size() > 3 else "smile"
		who.append(p)
	for i in 90:
		await get_tree().process_frame
	if v.has("close"):
		var p = who[0]
		var e: Vector3 = p.eye_point()
		cam.global_position = e + Vector3(-0.3, 0.0, 1.35)
		cam.look_at(e + Vector3(0, -0.035, 0))
	for p in who:
		p.look_at_me = cam.global_position
		if v.has("close"):
			p.features._next_blink = 99.0
	for i in 100:
		await get_tree().process_frame
	if v.has("react") and who[0].has_method("react"):
		who[0].react(v["react"])
		await get_tree().create_timer(0.9).timeout
	if v.has("say"):
		var line := ""
		for l in FileAccess.get_file_as_string("res://data/story/%s.txt" % v["close"]).split("\n"):      # her first long recorded line
			var t := l.strip_edges()
			if t.begins_with(v["close"] + " (") and t.length() > 90 and ResourceLoader.exists(Voice.file(v["close"], t.substr(t.find("): ") + 3))):
				line = t.substr(t.find("): ") + 3)
				break
		print(n, ": ", line)
		who[0].talking = true
		Voice.say(v["close"], line)
		for i in 4:                       # some moments of it; the page takes one
			await get_tree().create_timer(float(v["say"]) if i == 0 else 0.35).timeout
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, n, i], 0.93)
		Voice.stop()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.93)
	print("[shot] ", n, "  from ", cam.position, "  ahead ", -cam.basis.z)
	for p in who:
		p.queue_free()
	await get_tree().process_frame

func _at(s: String) -> Vector3:
	var p := s.split(",")
	var x := float(p[0])
	var z := float(p[2])
	return Vector3(x, float(p[1].substr(1)), z) if p[1].begins_with("=") else Vector3(x, maxf(0.0, w.height(x, z)) + float(p[1]), z)
