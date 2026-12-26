# Optional <slug>_QUIET_TAIL pairs specify the audited full first pass and
# trailing quiet ticks. Recheck against audio before changing either number.
# Album and Singles order. Keep this in SNOWBRO NNN chronological order.
SONGS := super-mario-land ribbon eh-eh-nothing-else-i-can-say \
	save-your-tears cyndi-lauper-medley a-few-knights-in-gerudo-valley \
	dire-dire-docks koopas-road bob-omb-battlefield file-select \
	there-must-be-an-angel welcome-to-paradise \
	rockin-around-the-christmas-tree live-and-learn green-hill-zone \
	ice-cap-zone risa-furanku-420 take-on-me bubble-bop smooth-criminal \
	severance rain-man super-mario-64-staff-roll what-im-made-of \
	its-8bit-time

# Also available for custom ROM and GBS playlists.
EXTRA_SONGS := maple-leaf-rag house-of-the-rising-sun

super-mario-land_SOURCE := ../super-mario-land
super-mario-land_XM := SONG.XM
super-mario-land_INSTRUMENTS := instruments.txt
super-mario-land_SONG_ASM := song.s
super-mario-land_MAIN_ASM := main.s
super-mario-land_PREFIX := super_mario_land
super-mario-land_QUIET_TAIL := 11870 140
super-mario-land_TITLE := SUPER MARIO LAND

ribbon_SOURCE := ../ribbon
ribbon_XM := SONG.XM
ribbon_INSTRUMENTS := instruments.txt
ribbon_SONG_ASM := song.s
ribbon_MAIN_ASM := main.s
ribbon_PREFIX := ribbon
ribbon_QUIET_TAIL := 9520 124
ribbon_TITLE := SAVE YOUR KISSES

file-select_SOURCE := ../file-select
file-select_XM := song.xm
file-select_INSTRUMENTS := instruments.txt
file-select_SONG_ASM := song.s
file-select_MAIN_ASM := main.s
file-select_PREFIX := file_select
file-select_QUIET_TAIL := 9120 211
file-select_TITLE := FILE SELECT
# File Select's ch2 change rate is phase-sensitive with the compilation's
# buffered Play Mode UI updates; the longer window keeps the aggregate stable.
file-select_DIFF_ARGS := --diff-frames 3600

green-hill-zone_SOURCE := ../green-hill-zone
green-hill-zone_XM := song.xm
green-hill-zone_INSTRUMENTS := instruments.txt
green-hill-zone_SONG_ASM := song.s
green-hill-zone_MAIN_ASM := main.s
green-hill-zone_PREFIX := green_hill_zone
green-hill-zone_QUIET_TAIL := 13536 192
green-hill-zone_TITLE := GREEN HILL ZONE
# Green Hill needs a longer aggregate window because ROM-level VBlank timing
# changes the sampled ch2 change rate over shorter windows.
green-hill-zone_DIFF_ARGS := --diff-frames 3600 --diff-count-tolerance 24

ice-cap-zone_SOURCE := ../ice-cap-zone
ice-cap-zone_XM := song.xm
ice-cap-zone_INSTRUMENTS := instruments.txt
ice-cap-zone_SONG_ASM := song.s
ice-cap-zone_MAIN_ASM := main.s
ice-cap-zone_PREFIX := ice_cap_zone
ice-cap-zone_TITLE := ICE CAP ZONE
# Ice Cap has the same short-window phase sensitivity as File Select after
# adopting the canonical buffered Play Mode UI update path.
ice-cap-zone_DIFF_ARGS := --diff-frames 3600

save-your-tears_SOURCE := ../save-your-tears
save-your-tears_XM := song.xm
save-your-tears_INSTRUMENTS := instruments.txt
save-your-tears_SONG_ASM := song.s
save-your-tears_MAIN_ASM := main.s
save-your-tears_PREFIX := save_your_tears
save-your-tears_QUIET_TAIL := 14784 252
save-your-tears_TITLE := SAVE YOUR TEARS

take-on-me_SOURCE := ../take-on-me
take-on-me_XM := song.xm
take-on-me_INSTRUMENTS := instruments.txt
take-on-me_SONG_ASM := song.s
take-on-me_MAIN_ASM := main.s
take-on-me_PREFIX := take_on_me
take-on-me_QUIET_TAIL := 13671 84
take-on-me_TITLE := TAKE ON ME

a-few-knights-in-gerudo-valley_SOURCE := ../a-few-knights-in-gerudo-valley
a-few-knights-in-gerudo-valley_XM := song.xm
a-few-knights-in-gerudo-valley_INSTRUMENTS := instruments.txt
a-few-knights-in-gerudo-valley_SONG_ASM := song.s
a-few-knights-in-gerudo-valley_MAIN_ASM := main.s
a-few-knights-in-gerudo-valley_PREFIX := a_few_knights_in_gerudo_valley
a-few-knights-in-gerudo-valley_QUIET_TAIL := 19947 232
a-few-knights-in-gerudo-valley_TITLE := A FEW KNIGHTS

bob-omb-battlefield_SOURCE := ../bob-omb-battlefield
bob-omb-battlefield_XM := song.xm
bob-omb-battlefield_INSTRUMENTS := instruments.txt
bob-omb-battlefield_SONG_ASM := song.s
bob-omb-battlefield_MAIN_ASM := main.s
bob-omb-battlefield_PREFIX := bob_omb_battlefield
bob-omb-battlefield_QUIET_TAIL := 9728 130
bob-omb-battlefield_TITLE := BOB-OMB BATTLE

bubble-bop_SOURCE := ../bubble-bop
bubble-bop_XM := song.xm
bubble-bop_INSTRUMENTS := instruments.txt
bubble-bop_SONG_ASM := song.s
bubble-bop_MAIN_ASM := main.s
bubble-bop_PREFIX := bubble_bop
bubble-bop_QUIET_TAIL := 8920 125
bubble-bop_TITLE := BUBBLE BOP
# Bubble Bop's standalone uses custom object/scrolling visualization while the
# compilation uses the generic indicator, so ch1 register-change sampling is
# more context-sensitive even though speed and frequency still match.
bubble-bop_DIFF_ARGS := --diff-frames 3600 --diff-change-tolerance 0.12

cyndi-lauper-medley_SOURCE := ../cyndi-lauper-medley
cyndi-lauper-medley_XM := song.xm
cyndi-lauper-medley_INSTRUMENTS := instruments.txt
cyndi-lauper-medley_SONG_ASM := song.s
cyndi-lauper-medley_MAIN_ASM := main.s
cyndi-lauper-medley_PREFIX := cyndi_lauper_medley
cyndi-lauper-medley_QUIET_TAIL := 20180 195
cyndi-lauper-medley_TITLE := CYNDI MEDLEY

dire-dire-docks_SOURCE := ../dire-dire-docks
dire-dire-docks_XM := song.xm
dire-dire-docks_INSTRUMENTS := instruments.txt
dire-dire-docks_SONG_ASM := song.s
dire-dire-docks_MAIN_ASM := main.s
dire-dire-docks_PREFIX := dire_dire_docks
dire-dire-docks_TITLE := DIRE DIRE DOCKS

eh-eh-nothing-else-i-can-say_SOURCE := ../eh-eh-nothing-else-i-can-say
eh-eh-nothing-else-i-can-say_XM := SONG.XM
eh-eh-nothing-else-i-can-say_INSTRUMENTS := instruments.txt
eh-eh-nothing-else-i-can-say_SONG_ASM := song.s
eh-eh-nothing-else-i-can-say_MAIN_ASM := main.s
eh-eh-nothing-else-i-can-say_PREFIX := eh_eh_nothing_else_i_can_say
eh-eh-nothing-else-i-can-say_QUIET_TAIL := 8960 116
eh-eh-nothing-else-i-can-say_TITLE := EH EH NOTHING

its-8bit-time_SOURCE := ../its-8bit-time
its-8bit-time_XM := song.xm
its-8bit-time_INSTRUMENTS := instruments.txt
its-8bit-time_SONG_ASM := song.s
its-8bit-time_MAIN_ASM := main.s
its-8bit-time_PREFIX := its_8bit_time
its-8bit-time_QUIET_TAIL := 9200 78
its-8bit-time_TITLE := IT'S 8-BIT TIME

koopas-road_SOURCE := ../koopas-road
koopas-road_XM := song.xm
koopas-road_INSTRUMENTS := instruments.txt
koopas-road_SONG_ASM := song.s
koopas-road_MAIN_ASM := main.s
koopas-road_PREFIX := koopas_road
koopas-road_QUIET_TAIL := 9814 112
koopas-road_TITLE := KOOPAS ROAD
koopas-road_DIFF_ARGS := --diff-frames 3600

live-and-learn_SOURCE := ../live-and-learn
live-and-learn_XM := song.xm
live-and-learn_INSTRUMENTS := instruments.txt
live-and-learn_SONG_ASM := song.s
live-and-learn_MAIN_ASM := main.s
live-and-learn_PREFIX := live_and_learn
live-and-learn_QUIET_TAIL := 16992 174
live-and-learn_TITLE := LIVE AND LEARN

rain-man_SOURCE := ../rain-man
rain-man_XM := song.xm
rain-man_INSTRUMENTS := instruments.txt
rain-man_SONG_ASM := song.s
rain-man_MAIN_ASM := main.s
rain-man_PREFIX := rain_man
rain-man_QUIET_TAIL := 11904 72
rain-man_TITLE := RAIN MAN
rain-man_DIFF_ARGS := --diff-frames 3600

rockin-around-the-christmas-tree_SOURCE := ../rockin-around-the-christmas-tree
rockin-around-the-christmas-tree_XM := song.xm
rockin-around-the-christmas-tree_INSTRUMENTS := instruments.txt
rockin-around-the-christmas-tree_SONG_ASM := song.s
rockin-around-the-christmas-tree_MAIN_ASM := main.s
rockin-around-the-christmas-tree_PREFIX := rockin_around_the_christmas_tree
rockin-around-the-christmas-tree_QUIET_TAIL := 12104 126
rockin-around-the-christmas-tree_TITLE := ROCKIN' AROUND

severance_SOURCE := ../severance
severance_XM := song.xm
severance_INSTRUMENTS := instruments.txt
severance_SONG_ASM := song.s
severance_MAIN_ASM := main.s
severance_PREFIX := severance
severance_QUIET_TAIL := 10024 105
severance_TITLE := SEVERANCE

smooth-criminal_SOURCE := ../smooth-criminal
smooth-criminal_XM := song.xm
smooth-criminal_INSTRUMENTS := instruments.txt
smooth-criminal_SONG_ASM := song.s
smooth-criminal_MAIN_ASM := main.s
smooth-criminal_PREFIX := smooth_criminal
smooth-criminal_QUIET_TAIL := 14826 322
smooth-criminal_TITLE := SMOOTH CRIMINAL
smooth-criminal_DIFF_ARGS := --diff-frames 3600 --diff-count-tolerance 18

super-mario-64-staff-roll_SOURCE := ../super-mario-64-staff-roll
super-mario-64-staff-roll_XM := song.xm
super-mario-64-staff-roll_INSTRUMENTS := instruments.txt
super-mario-64-staff-roll_SONG_ASM := song.s
super-mario-64-staff-roll_MAIN_ASM := main.s
super-mario-64-staff-roll_PREFIX := super_mario_64_staff_roll
super-mario-64-staff-roll_QUIET_TAIL := 13964 108
super-mario-64-staff-roll_TITLE := SM64 STAFF ROLL

there-must-be-an-angel_SOURCE := ../there-must-be-an-angel
there-must-be-an-angel_XM := song.xm
there-must-be-an-angel_INSTRUMENTS := instruments.txt
there-must-be-an-angel_SONG_ASM := song.s
there-must-be-an-angel_MAIN_ASM := main.s
there-must-be-an-angel_PREFIX := there_must_be_an_angel
there-must-be-an-angel_QUIET_TAIL := 12248 238
there-must-be-an-angel_TITLE := MUST BE AN ANGEL

welcome-to-paradise_SOURCE := ../welcome-to-paradise
welcome-to-paradise_XM := song.xm
welcome-to-paradise_INSTRUMENTS := instruments.txt
welcome-to-paradise_SONG_ASM := song.s
welcome-to-paradise_MAIN_ASM := main.s
welcome-to-paradise_PREFIX := welcome_to_paradise
welcome-to-paradise_QUIET_TAIL := 13360 99
welcome-to-paradise_TITLE := WELCOME PARADISE
welcome-to-paradise_DIFF_ARGS := --diff-frames 3600 --diff-count-tolerance 22

what-im-made-of_SOURCE := ../what-im-made-of
what-im-made-of_XM := song.xm
what-im-made-of_INSTRUMENTS := instruments.txt
what-im-made-of_SONG_ASM := song.s
what-im-made-of_MAIN_ASM := main.s
what-im-made-of_PREFIX := what_im_made_of
what-im-made-of_QUIET_TAIL := 13400 135
what-im-made-of_TITLE := WHAT I'M MADE OF

risa-furanku-420_SOURCE := ../risa-furanku-420
risa-furanku-420_XM := song.xm
risa-furanku-420_INSTRUMENTS := instruments.txt
risa-furanku-420_SONG_ASM := song.s
risa-furanku-420_MAIN_ASM := main.s
risa-furanku-420_SOURCE_ASSEMBLER := wla-gb
risa-furanku-420_PREFIX := risa_furanku_420
risa-furanku-420_TITLE := RISA FURANKU 420

maple-leaf-rag_SOURCE := ../maple-leaf-rag
maple-leaf-rag_XM := maple.xm
maple-leaf-rag_INSTRUMENTS := instruments.txt
maple-leaf-rag_SONG_ASM := song.s
maple-leaf-rag_MAIN_ASM := main.s
maple-leaf-rag_PREFIX := maple
maple-leaf-rag_XM_SPEED := 1
maple-leaf-rag_TITLE := MAPLE LEAF RAG
maple-leaf-rag_DIFF_ARGS := --diff-frames 11960

house-of-the-rising-sun_SOURCE := ../house-of-the-rising-sun
house-of-the-rising-sun_XM := house.xm
house-of-the-rising-sun_INSTRUMENTS := instruments.txt
house-of-the-rising-sun_SONG_ASM := song.s
house-of-the-rising-sun_MAIN_ASM := main.s
house-of-the-rising-sun_PREFIX := house
house-of-the-rising-sun_XM_SPEED := 1
house-of-the-rising-sun_TITLE := HOUSE RISING SUN
