-- Calepin et planche du Jodel D112 F-PIIM. Genere par son_fpiim.py.
-- * page affichee du calepin (onglets : masse, check-list ACBM, ACBM) et page de la check-list ;
-- * cle de magnetos dans l'ordre de la plaque du F-PIIM (OFF R L BOTH) -> ignition_key de X-Plane
--   (0 coupe, 1 gauche, 2 droite, 3 les deux) ; la cle suit aussi les magnetos commandes au clavier ;
-- * cle amovible (lf71dc/jodel/cle_presente), sans animation (proprietaire, 07/12/2026) : clic sur la cle posee sur
--   l'appui de la vitre gauche ou sur le barillet vide = la mettre au contact (sur OFF) ; molette sur la cle (bouton
--   rotatif d'X-Plane, cle_magnetos de -1 a 3) = OFF R L BOTH ; un cran sous OFF (-1) = la retirer (elle retourne sur
--   l'appui). Commandes pour le clavier ou un bouton : lf71dc/jodel/cle_mettre, cle_retirer, cle_mettre_retirer.
--   Sans cle, magnetos coupes, clavier compris.
--   Au chargement : au contact si le moteur tourne ou en vol, sur l'appui sinon ;
-- * bus radio : le F-PIIM n'a pas d'interrupteur avionique, la radio et le transpondeur suivent la batterie ;
-- * freins : ni freins aux pieds ni frein de parc sur le F-PIIM. En bout de course du palonnier, un systeme
--   bloque la roue du cote pousse : frein de 0 a 100 % sur les derniers 15 % de la course. Les freins du
--   joueur (axes, touche B, frein de parc) sont sans effet ;
-- * cales (case du calepin, lf71dc/jodel/cales) : tiennent l'avion au sol (frein de parc d'X-Plane),
--   posees au chargement moteur arrete au sol, retirees d'office en l'air ;
-- * verrou de mixture (lf71dc/jodel/verrou_mixture : 0 baisse, 1 leve) : loquet a charniere au-dessus de la tirette
--   rouge. Baisse sur la tirette enfoncee, il tombe dans l'encoche de la tige et la bloque plein riche (souris,
--   clavier ou levier de mixture sans effet) ; leve, la mixture est libre. Baisse sur la tirette tiree, il repose
--   sur la tige et bloque des qu'elle est renfoncee ;
-- * calibration de la manette des gaz (page 4 du calepin) : on note la valeur de l'axe joystick "Throttle" ou
--   "Throttle 1" au ralenti et plein gaz ; ensuite les gaz du moteur vont de 0 a 1 entre ces deux points (cran de
--   ralenti, zone d'inversion de poussee ou butee TOGA des manettes de liner). Reglage garde dans
--   Output/preferences/LF71DC_Jodel_D112_gaz.txt. Sans calibration ou sans manette : X-Plane gere les gaz ;
-- * GPS GNS 430 en option (case de la page 5 du calepin, lf71dc/jodel/gps) : bonus du simulateur, le F-PIIM est un
--   avion VFR de jour sans GPS. Unite 2 d'X-Plane (COM2 / NAV2 / GPS2) : la TY91 reste seule sur COM1. Option
--   eteinte (a chaque chargement) : boitier masque, GPS, COM2 et NAV2 coupes ; allumee : alimentes (avec le bus) et
--   COM2 en ecoute.

ign = find_dataref("sim/cockpit2/engine/actuators/ignition_key")
bat = find_dataref("sim/cockpit2/electrical/battery_on")
avio = find_dataref("sim/cockpit2/switches/avionics_power_on")

local TO_XP = {[0] = 0, [1] = 2, [2] = 1, [3] = 3}
local FROM_XP = {[0] = 0, [1] = 2, [2] = 1, [3] = 3, [4] = 3}

local function pos(v)
    return math.max(0, math.min(3, math.floor(v + 0.5)))
end

function cle_changed()
    if presente < 0.5 then cle = 0; ign[0] = 0; return end
    if cle < -0.5 then                               -- un cran sous OFF : la cle sort
        presente = 0; cle = 0; ign[0] = 0
        return
    end
    ign[0] = TO_XP[pos(cle)]
end

function cmd_cle(phase, duration)
    if phase ~= 0 then return end
    if presente >= 0.5 then
        if pos(cle) == 0 then presente = 0 end      -- ne se retire que sur OFF
    else
        presente = 1
        cle = 0
    end
    if presente < 0.5 then cle = 0; ign[0] = 0 end
end

function cmd_mettre(phase, duration)
    if phase == 0 and presente < 0.5 then presente = 1; cle = 0; ign[0] = 0 end
end

function cmd_retirer(phase, duration)
    if phase == 0 and presente >= 0.5 and pos(cle) == 0 then presente = 0; cle = 0; ign[0] = 0 end
end

local function sans_cle()
    if presente < 0.5 then
        cle = 0
        if ign[0] ~= 0 then ign[0] = 0 end
    end
end

yaw = find_dataref("sim/cockpit2/controls/yoke_heading_ratio")
toe_ovr = find_dataref("sim/operation/override/override_toe_brakes")
lbrake = find_dataref("sim/cockpit2/controls/left_brake_ratio")
rbrake = find_dataref("sim/cockpit2/controls/right_brake_ratio")
park = find_dataref("sim/cockpit2/controls/parking_brake_ratio")
agl = find_dataref("sim/flightmodel/position/y_agl")
rpm = find_dataref("sim/cockpit2/engine/indicators/engine_speed_rpm")

local BUTEE = 0.85              -- debut du freinage (fraction de la course du palonnier)

local function clamp01(v)
    return math.max(0, math.min(1, v))
end

local function freins()
    lbrake = clamp01((-yaw - BUTEE) / (1 - BUTEE))
    rbrake = clamp01((yaw - BUTEE) / (1 - BUTEE))
    if agl > 3 then cales = 0 end                -- en l'air : pas de cales
    if cales > 0.5 then park = 1 else park = 0 end
end

mix = find_dataref("sim/cockpit2/engine/actuators/mixture_ratio")
local mix_bloquee = false

local function verrou_mixture()
    if verrou_mix > 0.5 then
        mix_bloquee = false                      -- loquet leve : tirette libre
    elseif mix[0] >= 0.99 then
        mix_bloquee = true                       -- loquet baisse, tirette enfoncee : il tombe dans l'encoche
    end
    if mix_bloquee and mix[0] < 1 then mix[0] = 1 end
end

-- ------------------------------------------------ calibration de la manette des gaz
axe_use = find_dataref("sim/joystick/joystick_axis_assignments")
axe_val = find_dataref("sim/joystick/joystick_axis_values")
thr_ovr = find_dataref("sim/operation/override/override_throttles")
thro_use = find_dataref("sim/flightmodel/engine/ENGN_thro_use")
thro_all = find_dataref("sim/cockpit2/engine/actuators/throttle_ratio_all")

local FICHIER_GAZ = "Output/preferences/LF71DC_Jodel_D112_gaz.txt"
local AXE_GAZ = {[4] = 1, [20] = 2}        -- "Throttle" (tous moteurs), "Throttle 1"
local axe = -1
local cal_idle, cal_full = nil, nil
local ovr_mis = false

local function cal_ok()
    return cal_idle ~= nil and cal_full ~= nil and math.abs(cal_full - cal_idle) > 0.05
end

local function chercher_axe()
    local best, rang = -1, 9
    for i = 0, 499 do
        local r = AXE_GAZ[axe_use[i]]
        if r ~= nil and r < rang then best, rang = i, r end
    end
    axe = best
end

local function sauver()
    pcall(function()
        local f = io.open(FICHIER_GAZ, "w")
        if f then
            if cal_ok() then f:write(string.format("%.5f %.5f", cal_idle, cal_full)) end
            f:close()
        end
    end)
end

local function charger()
    pcall(function()
        local f = io.open(FICHIER_GAZ, "r")
        if f then
            local a, b = f:read("*n", "*n")
            f:close()
            if a and b then cal_idle, cal_full = a, b end
        end
    end)
end

local function gaz()
    if axe >= 0 then gaz_brut = math.floor(axe_val[axe] * 100 + 0.5) else gaz_brut = -1 end
    if cal_ok() and axe >= 0 then
        -- gaz du moteur = axe recale. On ne touche pas a throttle_ratio : X-Plane continue d'y ecrire la valeur
        -- brute de l'axe, et les deux valeurs alternaient (manettes qui sautaient quand on bougeait l'axe).
        local t = clamp01((axe_val[axe] - cal_idle) / (cal_full - cal_idle))
        thr_ovr = 1
        ovr_mis = true
        thro_use[0] = t
        gaz_levier = t
    else
        if ovr_mis then
            thr_ovr = 0
            ovr_mis = false
        end
        gaz_levier = thro_all
    end
    if cal_ok() then gaz_cal = 1 else gaz_cal = 0 end
    gaz_sortie = math.floor(thro_use[0] * 100 + 0.5)
end

function cmd_ralenti(phase, duration)
    if phase == 0 then
        chercher_axe()
        if axe >= 0 then cal_idle = axe_val[axe]; sauver() end
    end
end

function cmd_plein(phase, duration)
    if phase == 0 then
        chercher_axe()
        if axe >= 0 then cal_full = axe_val[axe]; sauver() end
    end
end

function cmd_effacer(phase, duration)
    if phase == 0 then cal_idle, cal_full = nil, nil; sauver() end
end

gaz_brut = create_dataref("lf71dc/jodel/gaz_brut", "number", function() end)        -- axe (%), -1 sans manette
gaz_sortie = create_dataref("lf71dc/jodel/gaz_sortie", "number", function() end)    -- gaz du moteur (%)
gaz_cal = create_dataref("lf71dc/jodel/gaz_cal", "number", function() end)          -- 1 : calibration active
gaz_levier = create_dataref("lf71dc/jodel/gaz_levier", "number", function() end)    -- position des manettes 3D (0..1)
create_command("lf71dc/jodel/gaz_cal_ralenti", "Jodel : calibrer la manette des gaz (ralenti)", cmd_ralenti)
create_command("lf71dc/jodel/gaz_cal_plein", "Jodel : calibrer la manette des gaz (plein gaz)", cmd_plein)
create_command("lf71dc/jodel/gaz_cal_effacer", "Jodel : effacer la calibration de la manette des gaz", cmd_effacer)

-- ------------------------------------------------ GPS GNS 430 en option (gps_fpiim.py)
gps2_pwr = find_dataref("sim/cockpit2/radios/actuators/gps2_power")
com2_pwr = find_dataref("sim/cockpit2/radios/actuators/com2_power")
nav2_pwr = find_dataref("sim/cockpit2/radios/actuators/nav2_power")
ecoute_com2 = find_dataref("sim/cockpit2/radios/actuators/audio_selection_com2")
lum = find_dataref("sim/cockpit2/switches/instrument_brightness_ratio")    -- [7] : ecran du GNS (gps_fpiim.RHEO)

local function gps_alim()
    local on = 0
    if gps > 0.5 then on = 1 end
    if gps2_pwr ~= on then gps2_pwr = on end
    if com2_pwr ~= on then com2_pwr = on end
    if nav2_pwr ~= on then nav2_pwr = on end
end

function gps_changed()
    gps_alim()
    if gps > 0.5 then ecoute_com2 = 1 else ecoute_com2 = 0 end
end

gps = create_dataref("lf71dc/jodel/gps", "number", gps_changed)

page = create_dataref("lf71dc/jodel/calepin_page", "number", function() end)
cales = create_dataref("lf71dc/jodel/cales", "number", function() end)
verrou_mix = create_dataref("lf71dc/jodel/verrou_mixture", "number", function() end)
checklist = create_dataref("lf71dc/jodel/checklist_page", "number", function() end)
cle = create_dataref("lf71dc/jodel/cle_magnetos", "number", cle_changed)
presente = create_dataref("lf71dc/jodel/cle_presente", "number", function() end)
create_command("lf71dc/jodel/cle_mettre_retirer", "Jodel : mettre ou retirer la cle des magnetos (retrait sur OFF)", cmd_cle)
create_command("lf71dc/jodel/cle_mettre", "Jodel : mettre la cle des magnetos au contact", cmd_mettre)
create_command("lf71dc/jodel/cle_retirer", "Jodel : retirer la cle des magnetos (sur OFF)", cmd_retirer)

function aircraft_load()
    presente = 1
    page = 0
    checklist = 0
    cle = FROM_XP[math.max(0, math.min(4, math.floor(ign[0] + 0.5)))]
    toe_ovr = 1
    verrou_mix = 0
    gps = 0                                     -- avion du club : sans GPS au chargement
    gps_changed()
    lum[7] = 1                                  -- ecran du GNS a pleine luminosite (reglage auto a la lumiere)
    freins()
    charger()
    chercher_axe()
    run_at_interval(chercher_axe, 2)
end

function flight_start()
    -- depart moteur arrete au sol : cales posees ; moteur tournant ou en vol : pas de cales
    if agl < 3 and rpm[0] < 100 then cales = 1 else cales = 0 end
    -- cle : au contact moteur tournant ou en vol, posee pres du coin de planche moteur arrete au sol
    if agl < 3 and rpm[0] < 100 then presente = 0; cle = 0; ign[0] = 0 else presente = 1 end
end

function aircraft_unload()
    toe_ovr = 0
    if ovr_mis then thr_ovr = 0 end
end

function before_physics()
    sans_cle()
    freins()
    gaz()
    verrou_mixture()
end

function after_physics()
    sans_cle()
    local k = math.max(0, math.min(4, math.floor(ign[0] + 0.5)))
    if k ~= 4 and TO_XP[pos(cle)] ~= k then
        cle = FROM_XP[k]
    end
    if bat[0] > 0.5 then avio = 1 else avio = 0 end
    gps_alim()
    freins()
    gaz()
    verrou_mixture()
end
