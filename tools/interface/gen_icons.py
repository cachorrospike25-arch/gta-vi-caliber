"""Draws the original Maré de Ferro icon set as plain SVG files.

Usage: python3 -I tools/interface/gen_icons.py [--sheet out.png]
One style for everything: 64-unit grid, 4-unit stroke, square caps, mitred
corners, small solid accents, pure white so the game can tint them.

Mini language, one drawing step per entry:
  "path"            stroked path          "!path"   filled path
  "w6 path"         stroke width 6        "%path"   filled, 40 % opacity
  ("c", x, y, r)    stroked circle        ("d", x, y, r)  filled dot
  ("r", x, y, w, h) filled rectangle
--sheet needs resvg_py and Pillow; the generator itself is standard library.
"""

import pathlib
import sys

OUT = pathlib.Path(__file__).resolve().parents[2] / "game/interface/icons"

CLOUD = "M17 44 H46 A10 10 0 0 0 48 24 A14 14 0 0 0 21 20 A12 12 0 0 0 17 44 Z"
CLOUD_UP = "M17 36 H46 A9 9 0 0 0 48 18 A13 13 0 0 0 22 14 A11 11 0 0 0 17 36 Z"
CAR = "M7 43 V33 L16 30 L23 19 H41 L49 30 L57 33 V43 Z"
SHIELD = "M32 7 L54 14 V31 C54 43 45 52 32 57 C19 52 10 43 10 31 V14 Z"
CROSS = "!M27 22 H37 V30 H45 V40 H37 V48 H27 V40 H19 V30 H27 Z"
WRENCH = ["w8 M17 47 L37 27", "w6 M53 16 L45 24 L40 19 L48 11 A13 13 0 1 0 53 16"]
HOUSE = ["M7 31 L32 9 L57 31", "M14 28 V55 H50 V28"]
SCISSORS = [("c", 17, 47, 7), ("c", 47, 47, 7), "M22 41 L46 9", "M42 41 L18 9"]
DUMBBELL = ["w6 M22 32 H42", "w6 M20 14 V50", "w6 M44 14 V50", "M11 21 V43", "M53 21 V43"]

ICONS = {
    # --- places -------------------------------------------------------------
    "safehouse": HOUSE + ["!M26 55 V38 H38 V55 Z"],
    "garage": ["M7 27 L32 11 L57 27 V55 H7 Z", "M17 55 V35 H47 V55", "M17 42 H47", "M17 49 H47"],
    "dealership": [CAR, ("d", 19, 44, 6), ("d", 45, 44, 6), "M21 30 H46", "M6 56 H58"],
    "custom_shop": WRENCH,
    "fuel": ["M12 55 V10 H37 V55", "M7 55 H42", "!M18 17 H31 V28 H18 Z",
             "M37 30 H43 V45 A4 4 0 0 0 51 45 V22 L43 14"],
    "market": ["M10 10 H54 L58 25 H6 Z", "M22 10 L20 25", "M32 10 V25", "M42 10 L44 25",
               "M11 25 V55", "M53 25 V55", "M11 41 H53"],
    "convenience": ["M7 26 H57 L51 55 H13 Z", "M18 26 L27 9", "M46 26 L37 9",
                    "M24 35 V46", "M32 35 V46", "M40 35 V46"],
    "clothing": ["M23 9 L7 19 L13 31 L19 28 V55 H45 V28 L51 31 L57 19 L41 9 A9 8 0 0 1 23 9 Z"],
    "gear": ["M15 55 V27 A17 17 0 0 1 49 27 V55 Z", "M25 10 V6 H39 V10", "M23 37 H41 V48 H23 Z",
             "M26 24 H38"],
    "barber": SCISSORS,
    "electronics": ["M17 17 H47 V47 H17 Z", "!M26 26 H38 V38 H26 Z", "M24 17 V8", "M40 17 V8",
                    "M24 56 V47", "M40 56 V47", "M17 24 H8", "M17 40 H8", "M56 24 H47",
                    "M56 40 H47"],
    "restaurant": ["M15 8 V21 A7 7 0 0 0 29 21 V8", "M22 8 V56",
                   "M42 56 V8 C51 12 53 25 49 36 H42"],
    "club": ["M24 46 V15 L51 9 V40", "M24 24 L51 18", ("d", 17, 46, 8), ("d", 44, 40, 8)],
    "bar": ["M9 11 H55 L32 36 Z", "M32 36 V55", "M20 55 H44", "!M18 17 H46 L38 25 H26 Z"],
    "bank": ["M7 24 L32 9 L57 24 Z", "M15 31 V46", "M26.5 31 V46", "M37.5 31 V46", "M49 31 V46",
             "M7 54 H57"],
    "realtor": [("c", 21, 21, 12), "M30 30 L54 54", "M46 46 L53 39", "M38 38 L44 32"],
    "police": [SHIELD, "!M32 18 L35.5 27.2 L45.3 27.7 L37.7 33.8 L40.2 43.3 L32 38 L23.8 43.3 "
               "L26.3 33.8 L18.7 27.7 L28.5 27.2 Z"],
    "hospital": ["!M24 8 H40 V24 H56 V40 H40 V56 H24 V40 H8 V24 H24 Z"],
    "landmark": ["M26 23 L21 56 H43 L38 23 Z", "M26 23 V13 H38 V23", "M23 13 L32 5 L41 13",
                 "M9 10 L18 15", "M55 10 L46 15", "!M24 36 H40 L41 45 H23 Z"],
    "office": ["M12 56 V9 H40 V56", "M40 25 H53 V56", "M7 56 H57", ("r", 19, 16, 5, 6),
               ("r", 28, 16, 5, 6), ("r", 19, 28, 5, 6), ("r", 28, 28, 5, 6), ("r", 19, 40, 5, 6),
               ("r", 28, 40, 5, 6)],
    "factory": ["M7 56 V28 L21 37 V28 L35 37 V9 H46 L50 56 Z", ("r", 15, 43, 6, 6),
                ("r", 27, 43, 6, 6)],
    "stadium": ["M7 27 A25 13 0 0 1 57 27 A25 13 0 0 1 7 27 Z",
                "M18 27 A14 6 0 0 1 46 27 A14 6 0 0 1 18 27 Z",
                "M7 27 V41 A25 13 0 0 0 57 41 V27", "M22 40 V52", "M42 40 V52"],
    "mall": ["M12 21 H52 L56 56 H8 Z", "M22 29 V17 A10 10 0 0 1 42 17 V29"],
    "campus": ["M4 25 L32 12 L60 25 L32 38 Z", "M16 32 V46 C22 53 42 53 48 46 V32",
               "M57 27 V45"],
    "gym": DUMBBELL,
    "airport": ["!M32 5 C35 5 36.5 9 36.5 14 V25 L58 38 V44 L36.5 37.5 V48 L43 53 V58 L32 55 L21 58 "
                "V53 L27.5 48 V37.5 L6 44 V38 L27.5 25 V14 C27.5 9 29 5 32 5 Z"],
    "secret": ["M5 32 C15 15 49 15 59 32 C49 49 15 49 5 32 Z", ("d", 32, 32, 8)],
    "leisure": [("c", 40, 11, 4), "M40 16 V39 A13 13 0 0 1 14 39 V31 L23 39"],
    "farm": ["M7 56 V28 L18 11 H46 L57 28 V56 Z", "M21 56 V36 H43 V56", "M21 36 L43 56",
             "M43 36 L21 56", "M27 23 H37"],
    "business": ["M7 19 H57 V53 H7 Z", "M22 19 V10 H42 V19", "M7 34 H57", ("r", 27, 30, 10, 9)],
    "boat": ["M5 40 H59 L50 55 H14 Z", "M29 40 V7", "!M34 11 L52 33 H34 Z"],
    "kiosk": ["M32 10 V56", "M7 30 A25 23 0 0 1 57 30 Z", "M20 56 H44"],
    "food_truck": ["M5 15 H41 V46 H5 Z", "M41 24 H51 L59 35 V46 H41", "!M12 22 H34 V32 H12 Z",
                   ("d", 17, 49, 6), ("d", 47, 49, 6)],
    "newspaper": ["M7 11 H47 V54 H13 L7 48 Z", "M47 21 H57 V54 H47", "!M14 18 H40 V29 H14 Z",
                  "M16 37 H38", "M16 45 H38"],
    "car_wash": ["M32 7 C42 21 49 30 49 40 A17 17 0 0 1 15 40 C15 30 22 21 32 7 Z",
                 "M24 41 A8 8 0 0 0 32 49"],
    "repair": ["w6 M14 50 L50 14", "!M46 6 L58 18 L50 24 L40 14 Z", "w6 M14 14 L22 22",
               "w8 M36 36 L50 50", "!M8 10 L10 8 L22 16 L16 22 Z"],
    "taxi": [CAR, ("d", 19, 44, 6), ("d", 45, 44, 6), "M21 30 H46", ("r", 25, 8, 14, 7)],
    # --- status -------------------------------------------------------------
    "health": ["!M32 56 L11 34 C3 24 9 10 21 10 C27 10 31 14 32 19 C33 14 37 10 43 10 C55 10 61 24 "
               "53 34 Z"],
    "armor": [SHIELD, "%" + SHIELD],
    "stamina": ["!M37 5 L13 36 H29 L25 59 L51 27 H35 Z"],
    "breath": [("c", 25, 38, 15), ("c", 47, 19, 8), ("d", 48, 45, 5)],
    "cash": ["M5 15 H59 V49 H5 Z", ("c", 32, 32, 8), ("r", 11, 29, 5, 6), ("r", 48, 29, 5, 6)],
    "card": ["M5 14 H59 V50 H5 Z", ("r", 5, 21, 54, 9), "M13 41 H27"],
    "coin": [("c", 32, 32, 24), "M41 23 C38 19 24 19 24 26 C24 34 41 30 41 38 C41 45 26 45 23 40",
             "M32 14 V50"],
    "sun": [("d", 32, 32, 11), "M32 5 V13", "M32 51 V59", "M5 32 H13", "M51 32 H59",
            "M13 13 L18.5 18.5", "M45.5 45.5 L51 51", "M51 13 L45.5 18.5", "M18.5 45.5 L13 51"],
    "moon": ["!M40 8 A25 25 0 1 0 56 44 A21 21 0 0 1 40 8 Z"],
    "cloud": [CLOUD],
    "cloudy": [CLOUD, "%" + CLOUD],
    "fog": ["M8 17 H46", "M17 28 H57", "M7 39 H49", "M19 50 H55"],
    "rain": [CLOUD_UP, "M20 44 L16 55", "M33 44 L29 55", "M46 44 L42 55"],
    "storm": [CLOUD_UP, "!M35 34 L22 49 H31 L27 61 L43 44 H34 Z"],
    "radio": ["M7 24 H57 V54 H7 Z", "M14 24 L46 8", ("c", 22, 39, 7), "M37 34 H49", "M37 44 H49"],
    "engine": ["M15 25 H24 V15 H41 V25 H48 V32 H57 V46 H48 V53 H23 L15 45 Z", "M7 28 V46"],
    "headlight": ["M31 13 C48 13 55 22 55 32 C55 42 48 51 31 51 Z", "M8 18 H21", "M8 32 H21",
                  "M8 46 H21"],
    "anchor": [("c", 32, 12, 6), "M32 18 V55", "M20 27 H44", "M9 39 C11 50 21 55 32 55 C43 55 53 50 "
               "55 39", "M5 46 L9 36 L18 42", "M59 46 L55 36 L46 42"],
    "compass": [("c", 32, 32, 25), "!M32 13 L38.5 32 L32 51 L25.5 32 Z", "M7 32 H13", "M51 32 H57"],
    "lifebuoy": [("c", 32, 32, 25), ("c", 32, 32, 11), "w9 M15 15 L24 24", "w9 M49 15 L40 24",
                 "w9 M15 49 L24 40", "w9 M49 49 L40 40"],
    "wheel_helm": [("c", 32, 32, 17), ("d", 32, 32, 5), "M32 5 V59", "M5 32 H59", "M13 13 L51 51",
                   "M51 13 L13 51"],
    "star_full": ["!M32 4 L32 32 L25.4 22.9 Z", "%M32 4 L32 32 L38.6 22.9 Z",
                  "!M58.6 23.3 L32 32 L38.6 22.9 Z", "%M58.6 23.3 L32 32 L42.7 35.5 Z",
                  "!M48.5 54.7 L32 32 L42.7 35.5 Z", "%M48.5 54.7 L32 32 L32 43.2 Z",
                  "!M15.5 54.7 L32 32 L32 43.2 Z", "%M15.5 54.7 L32 32 L21.3 35.5 Z",
                  "!M5.4 23.3 L32 32 L21.3 35.5 Z", "%M5.4 23.3 L32 32 L25.4 22.9 Z",
                  "w2 M32 4 L38.6 22.9 L58.6 23.3 L42.7 35.5 L48.5 54.7 L32 43.2 L15.5 54.7 L21.3 "
                  "35.5 L5.4 23.3 L25.4 22.9 Z"],
    "star_empty": ["w2 M32 4 L38.6 22.9 L58.6 23.3 L42.7 35.5 L48.5 54.7 L32 43.2 L15.5 54.7 L21.3 "
                   "35.5 L5.4 23.3 L25.4 22.9 Z"],
    "warning": ["M32 8 L58 54 H6 Z", "M32 26 V38", ("d", 32, 46, 3)],
    "info": ["M8 8 H56 V56 H8 Z", "w6 M32 30 V46", ("d", 32, 19, 4)],
    "check": ["w6 M9 33 L25 49 L55 15"],
    "cross": ["w6 M14 14 L50 50", "w6 M50 14 L14 50"],
    "lock": ["M12 28 H52 V56 H12 Z", "M20 28 V19 A12 12 0 0 1 44 19 V28", ("d", 32, 39, 4),
             "M32 41 V48"],
    "waypoint": ["M32 58 L15 33 A20 20 0 1 1 49 33 Z", ("d", 32, 23, 7)],
    "player": ["!M32 4 L55 58 L32 46 L9 58 Z"],
    "mission": ["M13 6 V58", "!M13 9 H52 L43 22 L52 35 H13 Z"],
    "side_job": ["M13 6 V58", "M13 9 H52 L43 22 L52 35 H13"],
    "event": ["w7 M32 8 V38", ("d", 32, 52, 5)],
    "person": [("c", 32, 19, 11), "M9 56 C9 43 19 37 32 37 C45 37 55 43 55 56 Z"],
    "car": [CAR, ("d", 19, 44, 6), ("d", 45, 44, 6), "M21 30 H46"],
    "moto": [("c", 14, 42, 9), ("c", 50, 42, 9), "M14 42 L24 26 H42 L50 42", "M24 26 L34 42 H50",
             "M36 15 H44 L46 26", "M17 23 H28"],
    "police_car": [CAR, ("d", 19, 44, 6), ("d", 45, 44, 6), "M21 30 H46", ("r", 24, 9, 7, 6),
                   ("r", 34, 9, 7, 6)],
    # --- menus --------------------------------------------------------------
    "map": ["M7 15 L23 9 L41 15 L57 9 V49 L41 55 L23 49 L7 55 Z", "M23 9 V49", "M41 15 V55"],
    "inventory": ["M15 55 V27 A17 17 0 0 1 49 27 V55 Z", "M25 10 V6 H39 V10", "M23 37 H41 V48 H23 Z",
                  "M26 24 H38"],
    "stats": ["w8 M12 54 V36", "w8 M25 54 V22", "w8 M38 54 V42", "w8 M51 54 V12"],
    "settings": ["M7 16 H57", "M7 32 H57", "M7 48 H57", ("r", 37, 9, 9, 14), ("r", 15, 25, 9, 14),
                 ("r", 32, 41, 9, 14)],
    "save": ["M9 9 H46 L55 18 V55 H9 Z", "M20 9 V24 H42 V9", "M18 55 V36 H46 V55"],
    "exit": ["M36 9 H11 V55 H36", "M26 32 H56", "M45 21 L56 32 L45 43"],
    "search": [("c", 27, 27, 18), "w6 M41 41 L56 56"],
    "filter": ["M7 11 H57 L38 34 V55 L26 48 V34 Z"],
    "plus": ["w6 M32 10 V54", "w6 M10 32 H54"],
    "minus": ["w6 M10 32 H54"],
    "trash": ["M10 18 H54", "M24 18 V9 H40 V18", "M15 18 L19 56 H45 L49 18", "M27 28 V46",
              "M37 28 V46"],
    "target": [("c", 32, 32, 19), ("d", 32, 32, 4), "M32 5 V18", "M32 46 V59", "M5 32 H18",
               "M46 32 H59"],
    "play": ["!M15 7 L55 32 L15 57 Z"],
    "load": ["M6 13 H24 L31 21 H58 V53 H6 Z", "M6 29 H58"],
    "left": ["w6 M42 10 L20 32 L42 54"],
    "right": ["w6 M22 10 L44 32 L22 54"],
    "up": ["w6 M10 42 L32 20 L54 42"],
    "down": ["w6 M10 22 L32 44 L54 22"],
    "monitor": ["M6 9 H58 V44 H6 Z", "M32 44 V55", "M19 55 H45"],
    "sound": ["M7 23 H19 L34 11 V53 L19 41 H7 Z", "M42 23 A13 13 0 0 1 42 41",
              "M48 14 A24 24 0 0 1 48 50"],
    "gamepad": ["M16 18 H48 C57 18 62 45 55 49 C49 52 45 42 41 40 H23 C19 42 15 52 9 49 C2 45 7 18 "
                "16 18 Z", "M22 24 V34", "M17 29 H27", ("d", 42, 26, 3), ("d", 47, 32, 3)],
    "keyboard": ["M4 15 H60 V49 H4 Z", ("r", 11, 22, 6, 6), ("r", 21, 22, 6, 6), ("r", 31, 22, 6, 6),
                 ("r", 41, 22, 12, 6), "M20 41 H44"],
    "accessibility": [("c", 32, 32, 26), ("d", 32, 17, 4), "M17 26 H47", "M32 26 V37 L24 51",
                      "M32 37 L40 51"],
    "eye_off": ["M5 32 C15 15 49 15 59 32 C49 49 15 49 5 32 Z", ("d", 32, 32, 8), "w5 M10 54 L54 10"],
    # --- phone --------------------------------------------------------------
    "phone": ["M17 5 H47 V59 H17 Z", "M17 48 H47", "M28 12 H36"],
    "message": ["M6 11 H58 V45 H31 L17 57 V45 H6 Z", "M16 23 H48", "M16 33 H38"],
    "contacts": ["M12 6 H54 V58 H12 Z", ("d", 33, 24, 7), "!M20 46 C20 38 26 34 33 34 C40 34 46 38 46 "
                 "46 Z", "M6 18 H12", "M6 32 H12", "M6 46 H12"],
    "camera": ["M6 19 H20 L25 11 H39 L44 19 H58 V53 H6 Z", ("c", 32, 35, 10)],
    "stocks": ["M8 7 V56 H58", "M17 44 L29 29 L39 37 L56 14", "M44 13 H57 V26"],
    "weather": [("d", 23, 22, 8), "M23 5 V9", "M7 22 H10", "M11.5 10.5 L14 13", "M34.5 10.5 L32 13",
                "M23 54 H48 A9 9 0 0 0 49 36 A12 12 0 0 0 27 34 A10 10 0 0 0 23 54 Z"],
    "calendar": ["M8 13 H56 V56 H8 Z", "M8 25 H56", "M20 6 V18", "M44 6 V18", ("r", 17, 33, 8, 6),
                 ("r", 29, 33, 8, 6), ("r", 41, 33, 8, 6), ("r", 17, 44, 8, 6), ("r", 29, 44, 8, 6)],
    "clock": [("c", 32, 32, 25), "M32 16 V33 L43 40"],
    "delivery": ["M4 15 H39 V46 H4 Z", "M39 25 H50 L60 36 V46 H39", ("d", 16, 49, 6), ("d", 48, 49, 6)],
    # --- shop ---------------------------------------------------------------
    "cart": ["M5 11 H14 L20 42 H50 L57 20 H16", ("d", 25, 52, 5), ("d", 45, 52, 5)],
    "tag": ["M8 8 H32 L58 34 L34 58 L8 32 Z", ("d", 21, 21, 5)],
    "paint": ["M9 9 H47 V25 H9 Z", "M47 17 H57 V34 H31 V41", ("r", 26, 41, 10, 17)],
    "wheel": [("c", 32, 32, 25), ("c", 32, 32, 14), ("d", 32, 32, 5), "M32 18 V27", "M32 37 V46",
              "M18 32 H27", "M37 32 H46"],
    "suspension": ["M17 7 H47", "M17 57 H47", "M44 14 L20 21 L44 29 L20 37 L44 45 L20 51"],
    "brake": [("c", 32, 32, 25), ("c", 32, 32, 8), "w9 M49 15 A24 24 0 0 1 55 40"],
    "gearbox": [("d", 14, 14, 6), ("d", 32, 14, 6), ("d", 50, 14, 6), ("d", 14, 50, 6),
                ("d", 32, 50, 6), "M14 14 V50", "M32 14 V50", "M50 14 V32 H14"],
    "plate": ["M4 18 H60 V47 H4 Z", "M13 33 H21", "M27 33 H37", "M43 33 H51", ("d", 11, 25, 2),
              ("d", 53, 25, 2)],
    "spoiler": ["M5 19 H59 V29 H5 Z", "M17 29 V47", "M47 29 V47", "M8 48 H56"],
    "tint": ["M7 47 L18 16 H46 L57 47 Z", "M20 40 L36 22", "M31 41 L45 25"],
    "light": ["M22 42 C14 36 13 28 13 25 A19 19 0 0 1 51 25 C51 28 50 36 42 42 V48 H22 Z",
              "M24 56 H40"],
    "horn": ["M7 25 H18 L43 12 V52 L18 39 H7 Z", "M51 24 V40"],
    "shirt": ["M23 9 L7 19 L13 31 L19 28 V55 H45 V28 L51 31 L57 19 L41 9 A9 8 0 0 1 23 9 Z"],
    "jacket": ["M23 9 L8 17 V53 H18 V32 V55 H46 V32 V53 H56 V17 L41 9 L32 21 Z", "M32 21 V55"],
    "pants": ["M17 8 H47 L51 56 H37 L32 28 L27 56 H13 Z", "M17 17 H47"],
    "shoes": ["M7 20 H23 L33 35 L51 39 C56 41 58 46 57 51 H7 Z", "M7 44 H56"],
    "hat": ["M11 41 C11 24 20 15 32 15 C44 15 53 25 53 41 Z", "w6 M6 45 H58"],
    "glasses": ["M5 24 H27 V40 H9 Z", "M59 24 H37 V40 H55 Z", "M27 28 H37"],
    "beard": ["M13 8 V34 C13 48 22 57 32 57 C42 57 51 48 51 34 V8",
              "!M15 33 C22 34 25 30 32 30 C39 30 42 34 49 33 C49 47 41 55 32 55 C23 55 15 47 15 33 Z"],
    "bed": ["M6 13 V55", "M6 45 H58 V55", "M6 33 H58 V45", "!M13 22 H29 V31 H13 Z"],
    "house": HOUSE,
    "heal": ["M8 17 H56 V55 H8 Z", "M23 17 V9 H41 V17", CROSS],
    "document": ["M13 6 H40 L51 17 V58 H13 Z", "M40 6 V17 H51", "M21 29 H43", "M21 38 H43",
                 "M21 47 H35"],
    "insurance": [SHIELD, "w6 M21 32 L29 40 L44 24"],
    "trend_up": ["!M32 12 L56 50 H8 Z"],
    "trend_down": ["!M32 52 L8 14 H56 Z"],
    # --- items --------------------------------------------------------------
    "equipment": ["M6 17 H57 V30 H36 L32 53 H18 L23 30 H6 Z", "M36 30 V38 H45 V30"],
    "ammo": ["M12 24 L18 11 L24 24 V54 H12 Z", "M26 24 L32 11 L38 24 V54 H26 Z",
             "M40 24 L46 11 L52 24 V54 H40 Z", "M12 45 H52"],
    "drink": ["M26 5 H38 V17 L46 28 V58 H18 V28 L26 17 Z", "!M18 36 H46 V50 H18 Z"],
    "food": ["M8 29 C8 12 56 12 56 29 Z", "w6 M9 38 H55", "M9 46 H55 V55 H9 Z"],
    "consumable": ["M8 29 C8 12 56 12 56 29 Z", "w6 M9 38 H55", "M9 46 H55 V55 H9 Z"],
    "tool": WRENCH,
    "collectible": ["M19 10 H45 L58 26 L32 56 L6 26 Z", "M6 26 H58", "M32 56 L22 26 L29 10",
                    "M32 56 L42 26 L35 10"],
    "fist": ["M12 25 H52 V43 L43 55 H21 L12 43 Z", "M22 25 V36", "M32 25 V36", "M42 25 V36",
             "M12 25 V16 H40 V25"],
    "mouse_left": ["M15 26 A17 20 0 0 1 49 26 V40 A17 18 0 0 1 15 40 Z", "M32 8 V28",
                   "!M15 28 V26 C15 15 22 7 32 7 V28 Z", "M15 28 H49"],
    "mouse_right": ["M15 26 A17 20 0 0 1 49 26 V40 A17 18 0 0 1 15 40 Z", "M32 8 V28",
                    "!M49 28 V26 C49 15 42 7 32 7 V28 Z", "M15 28 H49"],
    "mouse_wheel": ["M15 26 A17 20 0 0 1 49 26 V40 A17 18 0 0 1 15 40 Z", ("r", 28, 15, 8, 16)],
    "mouse_move": ["M20 27 A12 14 0 0 1 44 27 V38 A12 13 0 0 1 20 38 Z", "M32 14 V26",
                   "!M10 24 V40 L2 32 Z", "!M54 24 V40 L62 32 Z"],
}


def element(step) -> str:
    if isinstance(step, tuple):
        kind, *n = step
        if kind == "c":
            return f'<circle cx="{n[0]}" cy="{n[1]}" r="{n[2]}"/>'
        if kind == "d":
            return f'<circle cx="{n[0]}" cy="{n[1]}" r="{n[2]}" fill="#fff" stroke="none"/>'
        return f'<rect x="{n[0]}" y="{n[1]}" width="{n[2]}" height="{n[3]}" fill="#fff" stroke="none"/>'
    if step.startswith("!"):
        return f'<path d="{step[1:]}" fill="#fff" stroke="none"/>'
    if step.startswith("%"):
        return f'<path d="{step[1:]}" fill="#fff" fill-opacity="0.4" stroke="none"/>'
    if step.startswith("w"):
        width, path = step[1:].split(" ", 1)
        return f'<path d="{path}" stroke-width="{width}"/>'
    return f'<path d="{step}"/>'


def svg(steps) -> str:
    body = "\n  ".join(element(step) for step in steps)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64" '
        'fill="none" stroke="#fff" stroke-width="4" stroke-linecap="square" '
        f'stroke-linejoin="miter">\n  {body}\n</svg>\n'
    )


def sheet(path: str) -> None:
    import io

    import resvg_py
    from PIL import Image, ImageDraw

    columns, cell = 14, 104
    rows = -(-len(ICONS) // columns)
    image = Image.new("RGB", (columns * cell, rows * cell), (31, 45, 56))
    draw = ImageDraw.Draw(image)
    for i, (name, steps) in enumerate(ICONS.items()):
        x, y = i % columns * cell, i // columns * cell
        for size, dx in ((64, 4), (24, 74)):
            png = bytes(resvg_py.svg_to_bytes(svg_string=svg(steps), width=size, height=size))
            icon = Image.open(io.BytesIO(png)).convert("RGBA")
            image.paste(icon, (x + dx, y + 6), icon)
        draw.text((x + 4, y + 80), name, fill=(230, 207, 163))
    image.save(path)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.svg"):
        if old.stem not in ICONS:
            old.unlink()
    for name, steps in ICONS.items():
        (OUT / f"{name}.svg").write_text(svg(steps), encoding="utf-8")
    print(f"{len(ICONS)} icons in {OUT}")
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])


if __name__ == "__main__":
    main()
