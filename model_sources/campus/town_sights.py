"""The museum of spaceflight and the yards where crews practise: model_sources/campus/build.sh town sights [name ...]"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_sights_craft import *
from town_sights_hall import *
from town_sights_front import *
from town_sights_yards import *

# What stands in the hall is lit by it.
for name in ("engine", "capsules", "globe", "lander", "moon_car", "suits", "missions", "hall_cafe", "hall_seat"): PROPS[name] = lambda made=PROPS[name]: indoors(made())

if __name__ == "__main__": main()
