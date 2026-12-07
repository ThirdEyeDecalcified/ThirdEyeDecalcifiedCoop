#!/bin/sh
# Writes the next build number (commits so far + 1) to the mod's build.txt (shown on the
# loading screen and in the log). Run before each commit.
cd "$(dirname "$0")/.." && echo $(( $(git rev-list --count HEAD) + 1 )) > mod/ue4ss/Mods/OverkillCoop/build.txt && cat mod/ue4ss/Mods/OverkillCoop/build.txt
