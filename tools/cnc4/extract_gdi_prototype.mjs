import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const XML_ROOT = path.join(ROOT, 'refs/ea-modding-support/Tiberian Twilight/Xml/GDI');
const VGMSTREAM = path.join(ROOT, 'refs/ra3-mirage/vgmstream/vgmstream-cli.exe');
const REF_OUT = path.join(ROOT, 'refs/cnc4-gdi');
const ASSET_OUT = path.join(ROOT, 'iron_tide/assets/cnc4/gdi');

const TARGETS = [
  {
    id: 'C4GDI_CRAWLER',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerBStructure.xml'),
    container: 'GSX_CRAWLERB_SKN',
    skeleton: 'GSX_CRAWLERB_SKL',
    animPrefix: 'GSX_CRAWLERB_',
    icon: 'Btn_GDI_Crawler_B_str_tech1',
    dmgTexture: 'GUX_CrawlerB_DMG',
    skipSubmeshes: [],
    keepAnims: [/T[123]_BLDA$/i, /UT[123]_IDLA$/i, /UT[123]_DOPN$/i, /UT[123]$/i, /UT1-UT2$/i, /UT2-UT3$/i],
    audio: {
      select: ['GDI_CrawlerBOffense_VoiceSelect', 'GDI_CrawlerBOffense_VoiceSelectMS', 'GDI_CrawlerBOffense_VoiceDeploy'],
      attack: ['GDI_CrawlerBOffense_VoiceAttack'],
      die: ['GDI_CrawlerBOffense_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerBVehicle_DeployMS', 'GDI_CrawlerAVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      door_open: ['GDI_CrawlerBStructure_AnimationDoorOpen'],
      fire: ['GDI_CrawlerBOffense_CannonFire'],
      impact: ['GDI_CrawlerBOffense_CannonImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MCV',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerBVehicle.xml'),
    container: 'GUX_CRAWLERB_SKN',
    skeleton: 'GUX_CRAWLERB_SKL',
    animPrefix: 'GUX_CRAWLERB_',
    icon: 'Btn_GDI_Crawler_B_vhcl_tech1',
    dmgTexture: 'GUX_CrawlerB_DMG',
    skipSubmeshes: [/_UPG$/i],
    keepAnims: [/_IDLA$/i, /_IDLA_T2$/i, /_IDLA_T3$/i, /_MOVA$/i, /_MOVA_T2$/i, /_MOVA_T3$/i, /_MOVD$/i, /_MOVD_T2$/i, /_MOVD_T3$/i, /_DPLY$/i, /_TRNL$/i, /_TRNR$/i, /_DIEA$/i, /_DIEB$/i],
    audio: {
      select: ['GDI_CrawlerBOffense_VoiceSelect', 'GDI_CrawlerBOffense_VoiceSelectMS'],
      move: ['GDI_CrawlerBOffense_VoiceMove'],
      attack: ['GDI_CrawlerBOffense_VoiceAttack'],
      created: ['GDI_CrawlerBOffense_VoiceDeploy', 'GDI_CrawlerBOffense_VoiceSelect'],
      die: ['GDI_CrawlerBOffense_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerBVehicle_DeployMS', 'GDI_CrawlerAVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      move_start: ['GDI_CrawlerBVehicle_MoveStartMS'],
    },
  },
  {
    id: 'C4GDI_CRAWLER_DEF',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerAStructure.xml'),
    container: 'GSX_CRAWLERA_SKN',
    skeleton: 'GSX_CRAWLERA_SKL',
    animPrefix: 'GSX_CRAWLERA_',
    icon: 'Btn_GDI_Crawler_A_str_tech1',
    skipSubmeshes: [],
    keepAnims: [/T[123]_BLDA$/i, /UT[123]_IDLA$/i, /UT[123]_DOPN$/i, /UT[123]$/i, /UT1-UT2$/i, /UT2-UT3$/i],
    audio: {
      select: ['GDI_CrawlerADefense_VoiceSelect', 'GDI_CrawlerADefense_VoiceSelectMS'],
      attack: ['GDI_CrawlerADefense_VoiceAttack'],
      die: ['GDI_CrawlerADefense_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerAVehicle_DeployMS', 'GDI_CrawlerBVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      door_open: ['GDI_CrawlerBStructure_AnimationDoorOpen'],
      fire: ['GDI_CrawlerADefense_CannonWeaponFireMS', 'GDI_CrawlerBOffense_CannonFire'],
      impact: ['GDI_CrawlerBOffense_CannonImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MCV_DEF',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerAVehicle.xml'),
    container: 'GUX_CRAWLERA_SKN',
    skeleton: 'GUX_CRAWLERA_SKL',
    animPrefix: 'GUX_CRAWLERA_',
    icon: 'Btn_GDI_Crawler_A_vhcl_tech1',
    skipSubmeshes: [/_UPG$/i],
    keepAnims: [/_IDLA$/i, /_IDLA_T2$/i, /_MOVA$/i, /_MOVA_T2$/i, /_DPLY$/i, /_DPLY_T2$/i, /_TRNL$/i, /_TRNL_T2$/i, /_TRNR$/i, /_TRNR_T2$/i],
    audio: {
      select: ['GDI_CrawlerADefense_VoiceSelect', 'GDI_CrawlerADefense_VoiceSelectMS'],
      move: ['GDI_CrawlerADefense_VoiceMove'],
      attack: ['GDI_CrawlerADefense_VoiceAttack'],
      created: ['GDI_CrawlerADefense_VoiceDeploy', 'GDI_CrawlerADefense_VoiceSelect'],
      die: ['GDI_CrawlerADefense_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerAVehicle_DeployMS', 'GDI_CrawlerBVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      move_start: ['GDI_CrawlerADefense_MoveStartMS', 'GDI_CrawlerBVehicle_MoveStartMS'],
    },
  },
  {
    id: 'C4GDI_CRAWLER_SUP',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerCStructure.xml'),
    container: 'GSX_CRAWLERC_SKN',
    skeleton: 'GSX_CRAWLERC_SKL',
    animPrefix: 'GSX_CRAWLERC_',
    icon: 'Btn_GDI_Crawler_C_str_tech1',
    skipSubmeshes: [],
    keepAnims: [/T[123]_BLDA$/i, /UT[123]_AIDA$/i, /UT[123]_DOPN$/i, /UT[123]$/i, /UT1-UT2$/i, /UT2-UT3$/i],
    audio: {
      select: ['GDI_CrawlerCSupport_VoiceSelect', 'GDI_CrawlerCSupport_VoiceSelectMS'],
      attack: ['GDI_CrawlerCSupport_VoiceAttack'],
      die: ['GDI_CrawlerCSupport_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerCVehicle_DeployMS', 'GDI_CrawlerBVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      door_open: ['GDI_CrawlerBStructure_AnimationDoorOpen'],
      fire: ['GDI_CrawlerCSupport_RocketWeaponFire', 'GDI_Orca_AirA_RocketFire'],
      impact: ['GDI_MissileTurret_StrD_RocketWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MCV_SUP',
    xml: path.join(XML_ROOT, 'Crawlers/GDICrawlerCVehicle.xml'),
    container: 'GUX_CRAWLERC_SKN',
    skeleton: 'GUX_CRAWLERC_SKL',
    animPrefix: 'GUX_CRAWLERC_',
    icon: 'Btn_GDI_Crawler_C_vhcl_tech1',
    skipSubmeshes: [/_UPG$/i],
    keepAnims: [/_AIDA$/i, /_AIDD$/i, /_DPLY$/i],
    audio: {
      select: ['GDI_CrawlerCSupport_VoiceSelect', 'GDI_CrawlerCSupport_VoiceSelectMS'],
      move: ['GDI_CrawlerCSupport_VoiceMove'],
      attack: ['GDI_CrawlerCSupport_VoiceAttack'],
      created: ['GDI_CrawlerCSupport_VoiceDeploy', 'GDI_CrawlerCSupport_VoiceSelect'],
      die: ['GDI_CrawlerCSupport_VoiceDie', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      deploy: ['GDI_CrawlerCVehicle_DeployMS', 'GDI_CrawlerBVehicle_DeployMS'],
      undeploy: ['GDI_CrawlerBVehicle_UndeployMS'],
      move_start: ['GDI_CrawlerCSupport_MoveStart', 'GDI_Orca_AirA_MoveStart'],
    },
  },
  {
    id: 'C4GDI_GUARDIAN',
    xml: path.join(XML_ROOT, 'Structures/GDIStructureC.xml'),
    container: 'GSL_STRUCTUREC_SKN',
    skeleton: 'GSL_STRUCTUREC_SKL',
    animPrefix: 'GSL_STRUCTUREC_',
    icon: 'Btn_GDI_Structure_C_tech1',
    dmgTexture: 'GSL_StructureC_DMG',
    skipSubmeshes: [],
    keepAnims: [/_AIDA$/i, /_ATKA$/i, /_BLDA$/i],
    audio: {
      select: ['GDI_GuardianCannon_StrC_Select', 'GDI_GuardianCannon_StrC_SelectMS'],
      deploy: ['NOD_GenericTurret_Deploy'],
      die: ['VehicleMedium_DieExplosion', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      fire: ['GDI_GuardianCannon_StrC_CannonWeaponFire'],
      impact: ['GDI_GuardianCannon_StrC_CannonWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MISSILE',
    xml: path.join(XML_ROOT, 'Structures/GDIStructureD.xml'),
    container: 'GSL_STRUCTURED_SKN',
    skeleton: 'GSL_STRUCTURED_SKL',
    animPrefix: 'GSL_STRUCTURED_',
    icon: 'Btn_GDI_Structure_D_tech1',
    dmgTexture: 'GSL_StructureD_DMG',
    skipSubmeshes: [],
    keepAnims: [/_AIDA$/i, /_AIDU$/i, /_BLDA$/i],
    audio: {
      select: ['GDI_MissileTurret_StrD_Select', 'GDI_MissileTurret_StrD_SelectMS'],
      deploy: ['GDI_MissileTurret_StrD_Deploy1', 'GDI_MissileTurret_StrD_Deploy2'],
      die: ['VehicleMedium_DieExplosion', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      fire: ['GDI_MissileTurret_StrD_RocketFire'],
      impact: ['GDI_MissileTurret_StrD_RocketWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_TROOPER',
    xml: path.join(XML_ROOT, 'Units/GDIInfantryR.xml'),
    container: 'GDIINFANTRYR_SKN',
    skeleton: 'GDIINFANTRYR_SKL',
    animPrefix: 'GDIINFANTRYR_',
    icon: 'Btn_GDI_Infantry_R',
    skipSubmeshes: [/\.UPGRADES$/i, /_UPG$/i],
    keepAnims: [/_BIDA$/i, /_AIDA$/i, /_BIFA$/i, /_BIFB$/i, /_AIFA$/i, /_AIFB$/i, /_ATKA$/i, /_RUNA$/i, /_BATA$/i, /_ABTA$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i, /_DIEB$/i, /_DIEC$/i],
    audio: {
      select: ['GDI_InfRZoneTrooper_VoiceSelect', 'GDI_InfRZoneTrooper_VoiceSelectMS'],
      move: ['GDI_InfRZoneTrooper_VoiceMove'],
      attack: ['GDI_InfRZoneTrooper_VoiceAttack', 'GDI_InfRZoneTrooper_VoiceMoveAttack'],
      created: ['GDI_InfRZoneTrooper_VoiceCreate'],
      die: ['GDI_InfRZoneTrooper_VoiceDie'],
      fire: ['GDI_ZoneTrooper_InfR_CannonFire'],
    },
  },
  {
    id: 'C4GDI_HUNTER',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleV.xml'),
    container: 'GUVEHICLEV_SKN',
    skeleton: 'GUVEHICLEV_SKL',
    animPrefix: 'GUVEHICLEV_',
    icon: 'Btn_GDI_Vehicle_V',
    dmgTexture: 'GUVehicleV_D',
    skipSubmeshes: [/_UPG$/i, /\.BARREL02$/i],
    keepAnims: [/_IDLA$/i, /_MOVA$/i],
    audio: {
      select: ['GDI_VehVHunter_VoiceSelect', 'GDI_VehVHunter_VoiceSelectMS'],
      move: ['GDI_VehVHunter_VoiceMove'],
      attack: ['GDI_VehVHunter_VoiceAttack', 'GDI_VehVHunter_VoiceMoveAttack'],
      created: ['GDI_VehVHunter_VoiceCreate'],
      die: ['GDI_VehVHunter_VoiceDie', 'VehicleMedium_DieExplosion'],
      move_start: ['GDI_VehicleV_MoveStart'],
      fire: ['GDI_Hunter_VehV_CannonFire'],
      impact: ['GDI_GuardianCannon_StrC_CannonWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_TITAN',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleAE.xml'),
    container: 'GUVEHICLEAE_SKN',
    skeleton: 'GUVEHICLEAE_SKL',
    animPrefix: 'GUVEHICLEAE_',
    icon: 'Btn_GDI_Vehicle_AE_tech1',
    dmgTexture: 'GUVehicleAE_DMG',
    skipSubmeshes: [],
    keepAnims: [/_BIDA$/i, /_AIDA$/i, /_AIDB$/i, /_BIFA$/i, /_BIFB$/i, /_AIFA$/i, /_AIFB$/i, /_AIFC$/i, /_ATKA$/i, /_ATKB$/i, /_ATKC$/i, /_BLDA$/i, /_RUNA$/i, /_RUNB$/i, /_RUNC$/i, /_RUND$/i, /_TRNL$/i, /_TRNR$/i, /_BATA$/i, /_BATB$/i, /_ABTA$/i, /_DSEL$/i, /_DSELB$/i, /_EMPA$/i, /_DIEA$/i, /_DIEB$/i, /_DIEC$/i],
    audio: {
      select: ['GDI_VehAETitan_VoiceSelect', 'GDI_VehAETitan_VoiceSelectMS'],
      move: ['GDI_VehAETitan_VoiceMove'],
      attack: ['GDI_VehAETitan_VoiceAttack', 'GDI_VehAETitan_VoiceMoveAttack'],
      created: ['GDI_VehAETitan_VoiceCreate'],
      die: ['GDI_VehAETitan_VoiceDie', 'VehicleMedium_DieExplosion', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      move_start: ['GDI_VehicleAE_MoveStart'],
      fire: ['GDI_Medium_LaserMS', 'GDI_Medium_Laser'],
    },
  },
  {
    id: 'C4GDI_ORCA',
    xml: path.join(XML_ROOT, 'Units/GDIAircraftA.xml'),
    container: 'GUM_AIRCRAFTA_SKN',
    skeleton: 'GUM_AIRCRAFTA_SKL',
    animPrefix: 'GUM_AIRCRAFTA_',
    icon: 'Btn_GDI_Aircraft_A',
    dmgTexture: 'GUM_AircraftA_DMG',
    skipSubmeshes: [/_UPG$/i],
    keepAnims: [/_AIDA$/i, /_AIDD$/i, /_ATKA$/i, /_MOVA$/i, /_MOVD$/i, /_RVRS$/i, /_ACLA$/i, /_DCLA$/i, /_TRNL$/i, /_TRNR$/i, /_TKFA$/i, /_LNDA$/i],
    audio: {
      select: ['GDI_AirAOrca_VoiceSelect', 'GDI_AirAOrca_VoiceSelectMS'],
      move: ['GDI_AirAOrca_VoiceMove'],
      attack: ['GDI_AirAOrca_VoiceAttack', 'GDI_AirAOrca_VoiceMoveAttack'],
      created: ['GDI_AirAOrca_VoiceCreate'],
      die: ['GDI_AirAOrca_VoiceDie', 'GDI_Orca_VoiceDie', 'VehicleMedium_DieExplosion', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      move_start: ['GDI_Orca_AirA_MoveStart'],
      fire: ['GDI_Orca_AirA_RocketFire'],
      impact: ['GDI_MissileTurret_StrD_RocketWeaponImpactExplosion'],
      ammo_load: ['GDI_Orca_AirA_AmmoLoadOne', 'GDI_Orca_AmmoLoadOne'],
      ammo_reloaded: ['GDI_Orca_AirA_AmmoReloaded'],
    },
  },
  {
    id: 'C4GDI_BULLDOG',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleA.xml'),
    container: 'GUVEHICLEA_SKN',
    skeleton: 'GUVEHICLEA_SKL',
    animPrefix: 'GUVEHICLEA_',
    icon: 'Btn_GDI_Vehicle_A_tech1',
    dmgTexture: 'GUVehicleA_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_IDLA$/i, /_RUNA$/i, /_MOVA$/i, /_ATKA$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehABulldog_VoiceSelect', 'GDI_VehABulldog_VoiceSelectMS'],
      move: ['GDI_VehABulldog_VoiceMove'],
      attack: ['GDI_VehABulldog_VoiceAttack', 'GDI_VehABulldog_VoiceMoveAttack'],
      created: ['GDI_VehABulldog_VoiceCreate'],
      die: ['VehicleSmall_DieExplosion', 'VehicleMedium_DieExplosion'],
      move_start: ['GDI_Bulldog_VehA_MoveStart'],
      fire: ['GDI_Bulldog_VehA_AutoShotgunWeaponFire'],
    },
  },
  {
    id: 'C4GDI_TALON',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleAC.xml'),
    container: 'GUS_VEHICLEAC_SKN',
    skeleton: 'GUS_VEHICLEAC_SKL',
    animPrefix: 'GUS_VEHICLEAC_',
    icon: 'Btn_GDI_Vehicle_AC_tech1',
    dmgTexture: 'GUS_VehicleAC_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_MOVA$/i, /_MOVD$/i, /_RVRS$/i, /_ATKA$/i, /_BATA$/i, /_DSEL$/i, /_AIDD$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehACTalon_VoiceSelect', 'GDI_VehACTalon_VoiceSelectMS'],
      move: ['GDI_VehACTalon_VoiceMove'],
      attack: ['GDI_VehACTalon_VoiceAttack', 'GDI_VehACTalon_VoiceMoveAttack'],
      created: ['GDI_VehACTalon_VoiceCreate'],
      die: ['VehicleSmall_DieExplosion', 'VehicleMedium_DieExplosion'],
      move_start: ['GDI_Talon_VehAC_MoveStart'],
      fire: ['GDI_Talon_VehAC_RocketFire'],
      impact: ['GDI_MissileTurret_StrD_RocketWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_STRIKER',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleAD.xml'),
    container: 'GUS_VEHICLEAD_SKN',
    skeleton: 'GUS_VEHICLEAD_SKL',
    animPrefix: 'GUS_VEHICLEAD_',
    icon: 'Btn_GDI_Vehicle_AD_tech1',
    dmgTexture: 'GUS_VehicleAD_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_AIFA$/i, /_AIFB$/i, /_BIFA$/i, /_BIFB$/i, /_MOVA$/i, /_MOVD$/i, /_TRNL$/i, /_TRNR$/i, /_ATKA$/i, /_ATKB$/i, /_BATA$/i, /_DSEL$/i, /_EMPA$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i, /_DIEB$/i],
    audio: {
      select: ['GDI_VehADStriker_VoiceSelect', 'GDI_VehADStriker_VoiceSelectMS'],
      move: ['GDI_VehADStriker_VoiceMove'],
      attack: ['GDI_VehADStriker_VoiceAttack', 'GDI_VehADStriker_VoiceMoveAttack'],
      created: ['GDI_VehADStriker_VoiceCreate'],
      die: ['VehicleSmall_DieExplosion', 'VehicleMedium_DieExplosion'],
      move_start: ['GDI_VehicleAD_MoveStart'],
      fire: ['GDI_Striker_VehAD_LaserWeaponFire', 'GDI_Medium_LaserMS'],
    },
  },
  {
    id: 'C4GDI_WOLF',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleAB.xml'),
    container: 'GUM_VEHICLEAB_SKN',
    skeleton: 'GUM_VEHICLEAB_SKL',
    animPrefix: 'GUM_VEHICLEAB_',
    icon: 'Btn_GDI_Vehicle_AB_tech1',
    dmgTexture: 'GUM_VehicleAB_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_IDLA$/i, /_MOVA$/i, /_ATKA$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehABWolf_VoiceSelect', 'GDI_VehABWolf_VoiceSelectMS'],
      move: ['GDI_VehABWolf_VoiceMove'],
      attack: ['GDI_VehABWolf_VoiceAttack', 'GDI_VehABWolf_VoiceMoveAttack'],
      created: ['GDI_VehABWolf_VoiceCreate'],
      die: ['VehicleMedium_DieExplosion'],
      move_start: ['GDI_VehicleAB_MoveStart'],
      fire: ['GDI_Wolf_VehAB_MachineGunFire', 'GDI_Bulldog_VehA_AutoShotgunWeaponFire'],
    },
  },
  {
    id: 'C4GDI_COMMANDO',
    xml: path.join(XML_ROOT, 'Units/GDICommandoA.xml'),
    container: 'GUS_COMMANDOA_SKN',
    skeleton: 'GUS_COMMANDOA_SKL',
    animPrefix: 'GUS_COMMANDOA_',
    icon: 'Btn_GDI_Commando_A',
    dmgTexture: '',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_AIFA$/i, /_AIFB$/i, /_BIFA$/i, /_BIFB$/i, /_RUNA$/i, /_ATKA$/i, /_ATKB$/i, /_ATKC$/i, /_ATKD$/i, /_ATKE$/i, /_ATKF$/i, /_ATKG$/i, /_BATA$/i, /_DSEL$/i, /_EMPA$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i, /_DIEB$/i, /_DIEC$/i, /_DIED$/i],
    audio: {
      select: ['GDI_Commando_VoiceSelect', 'GDI_Commando_VoiceSelectMS'],
      move: ['GDI_Commando_VoiceMove'],
      attack: ['GDI_Commando_VoiceAttack', 'GDI_Commando_VoiceMoveAttack'],
      created: ['GDI_Commando_VoiceCreate'],
      die: ['GDI_InfRZoneTrooper_VoiceDie'],
      fire: ['GDI_CommmandoA_LaserWeaponFire', 'GDI_ZoneTrooper_InfR_CannonFire'],
    },
  },
  {
    id: 'C4GDI_SHOCKWAVE',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleP.xml'),
    container: 'GUM_VEHICLEP_SKN',
    skeleton: 'GUM_VEHICLEP_SKL',
    animPrefix: 'GUM_VEHICLEP_',
    icon: 'Btn_GDI_Vehicle_P_tech1',
    dmgTexture: 'GUM_VehicleP_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_AIDD$/i, /_MOVA$/i, /_MOVD$/i, /_ATKA$/i, /_BATA$/i, /_DSEL$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehPShockwave_VoiceSelect', 'GDI_VehPShockwave_VoiceSelectMS'],
      move: ['GDI_VehPShockwave_VoiceMove'],
      attack: ['GDI_VehPShockwave_VoiceAttack', 'GDI_VehPShockwave_VoiceMoveAttack'],
      created: ['GDI_VehPShockwave_VoiceCreate'],
      die: ['VehicleMedium_DieExplosion'],
      move_start: ['GDI_Shockwave_VehP_MoveStart'],
      fire: ['GDI_Shockwave_VehP_SonicBlastWeaponFireMS', 'GDI_Shockwave_VehP_SonicBlastWeaponFire'],
      impact: ['GDI_GuardianCannon_StrC_CannonWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_SANDSTORM',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleH.xml'),
    container: 'GUVEHICLEH_SKN',
    skeleton: 'GUVEHICLEH_SKL',
    animPrefix: 'GUVEHICLEH_',
    icon: 'Btn_GDI_Vehicle_H',
    dmgTexture: 'GUVehicleH_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_BIFA$/i, /_ATKA$/i, /_BATA$/i, /_ABTA$/i, /_DSEL$/i, /_JMP1$/i, /_JMP2$/i, /_JMP3$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehHSandstorm_VoiceSelect', 'GDI_VehHSandstorm_VoiceSelectMS'],
      move: ['GDI_VehHSandstorm_VoiceMove'],
      attack: ['GDI_VehHSandstorm_VoiceAttack', 'GDI_VehHSandstorm_VoiceMoveAttack'],
      created: ['GDI_VehHSandstorm_VoiceCreate'],
      die: ['VehicleMedium_DieExplosion'],
      move_start: ['GDI_VehicleH_MoveStart'],
      fire: ['GDI_Sandstorm_VehH_RocketFire'],
      impact: ['GDI_MissileTurret_StrD_RocketWeaponImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MAMMOTH',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleD.xml'),
    container: 'GUL_VEHICLED_SKN',
    skeleton: 'GUL_VEHICLED_SKL',
    animPrefix: 'GUL_VEHICLED_',
    icon: 'Btn_GDI_Vehicle_D_tech1',
    dmgTexture: 'GUL_VehicleD_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_IDLA$/i, /_MOVA$/i, /_ATKA$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehDMammothTank_VoiceSelect', 'GDI_VehDMammothTank_VoiceSelectMS'],
      move: ['GDI_VehDMammothTank_VoiceMove'],
      attack: ['GDI_VehDMammothTank_VoiceAttack', 'GDI_VehDMammothTank_VoiceMoveAttack'],
      created: ['GDI_VehDMammothTank_VoiceCreate'],
      die: ['VehicleLarge_DieExplosion', 'VehicleMedium_DieExplosion'],
      move_start: ['MammothMoveStart', 'GDI_VehicleV_MoveStart'],
      fire: ['GDI_MammothTank_CannonFireMS', 'GDI_Hunter_VehV_CannonFire'],
      impact: ['GDI_CrawlerBOffense_CannonImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_MASTODON',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleL.xml'),
    container: 'GUVEHICLEL_SKN',
    skeleton: 'GUVEHICLEL_SKL',
    animPrefix: 'GUVEHICLEL_',
    icon: 'Btn_GDI_Vehicle_L',
    dmgTexture: 'GUVehicleL_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_AIDA$/i, /_BIDA$/i, /_BLDA$/i, /_MOVA$/i, /_MOVD$/i, /_MOVD2$/i, /_TRNL$/i, /_TRNR$/i, /_ATKA$/i, /_BATA$/i, /_ABTA$/i, /_DSEL$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehLMastodon_VoiceSelect', 'GDI_VehLMastodon_VoiceSelectMS'],
      move: ['GDI_VehLMastodon_VoiceMove'],
      attack: ['GDI_VehLMastodon_VoiceAttack', 'GDI_VehLMastodon_VoiceMoveAttack'],
      created: ['GDI_VehLMastodon_VoiceCreate'],
      die: ['VehicleLarge_DieExplosion', 'GDI_CrawlerBVehicle_DieExplosionMS'],
      move_start: ['GDI_VehicleL_MoveStart'],
      fire: ['GDI_CrawlerBOffense_CannonFire', 'GDI_MammothTank_CannonFireMS'],
      impact: ['GDI_CrawlerBOffense_CannonImpactExplosion'],
    },
  },
  {
    id: 'C4GDI_REFRACTOR',
    xml: path.join(XML_ROOT, 'Units/GDIVehicleAF.xml'),
    container: 'GUL_VEHICLEAF_SKN',
    skeleton: 'GUL_VEHICLEAF_SKL',
    animPrefix: 'GUL_VEHICLEAF_',
    icon: 'Btn_GDI_Vehicle_AF',
    dmgTexture: 'GUL_VehicleAF_DMG',
    skipSubmeshes: [/\.FXMUZZLE/i],
    keepAnims: [/_IDLA$/i, /_MOVA$/i, /_ATKA1$/i, /_ATKA2$/i, /_ATKA3$/i, /_DIEA$/i],
    audio: {
      select: ['GDI_VehAFRefractor_VoiceSelect', 'GDI_VehAFRefractor_VoiceSelectMS'],
      move: ['GDI_VehAFRefractor_VoiceMove'],
      attack: ['GDI_VehAFRefractor_VoiceAttack', 'GDI_VehAFRefractor_VoiceMoveAttack'],
      created: ['GDI_VehAFRefractor_VoiceCreate'],
      die: ['VehicleLarge_DieExplosion', 'VehicleMedium_DieExplosion'],
      move_start: ['GDI_Refractor_VehAF_MoveStart'],
      fire: ['GDI_Refractor_VehAF_LaserWeaponFire', 'GDI_Medium_LaserMS'],
    },
  },
  {
    id: 'C4GDI_DROPPOD',
    xml: path.join(XML_ROOT, 'Props/GDIDropPodBase.xml'),
    container: 'GDI_CRAWLER_DP_SKN',
    skeleton: 'GDI_CRAWLER_DP_SKL',
    animPrefix: 'GDI_CRAWLER_DP_',
    icon: '',
    skipSubmeshes: [/\.FXGLOW/i],
    keepAnims: [/_MOVC$/i],
    audio: {},
  },
];

// ---------- RefPack & BIG4 ----------
function unpack(data) {
  if (data.length < 2 || data[1] !== 0xfb || (data[0] !== 0x10 && data[0] !== 0x90)) return data;
  const width = (data[0] & 0x80) ? 4 : 3;
  let expected = 0;
  for (let i = 0; i < width; i++) expected = expected * 256 + data[2 + i];
  let p = 2 + width;
  const out = Buffer.allocUnsafe(expected);
  let op = 0;
  while (p < data.length) {
    const a = data[p++];
    let lit = 0, cnt = 0, off = 0, fin = false;
    if (a < 0x80) { const b = data[p++]; lit = a & 3; cnt = ((a & 0x1c) >> 2) + 3; off = ((a & 0x60) << 3) + b + 1; }
    else if (a < 0xc0) { const b = data[p++], c = data[p++]; lit = b >> 6; cnt = (a & 0x3f) + 4; off = ((b & 0x3f) << 8) + c + 1; }
    else if (a < 0xe0) { const b = data[p++], c = data[p++], d = data[p++]; lit = a & 3; cnt = ((a & 0xc) << 6) + d + 5; off = ((a & 0x10) << 12) + (b << 8) + c + 1; }
    else if (a < 0xfc) { lit = ((a & 0x1f) << 2) + 4; }
    else { lit = a & 3; fin = true; }
    data.copy(out, op, p, p + lit); op += lit; p += lit;
    for (let i = 0; i < cnt; i++) { out[op] = out[op - off]; op++; }
    if (fin) break;
  }
  return out.subarray(0, op);
}

class BigArchive {
  constructor(filePath) {
    this.fd = fs.openSync(filePath, 'r');
    const h = Buffer.alloc(16);
    fs.readSync(this.fd, h, 0, 16, 0);
    const count = h.readUInt32BE(8);
    const szAll = fs.statSync(filePath).size;
    const tbl = Buffer.alloc(Math.min(8 * 1024 * 1024, szAll - 16));
    fs.readSync(this.fd, tbl, 0, tbl.length, 16);
    this.entries = new Map();
    let pos = 0;
    for (let i = 0; i < count; i++) {
      const off = tbl.readUInt32BE(pos), sz = tbl.readUInt32BE(pos + 4); pos += 8;
      const end = tbl.indexOf(0, pos);
      const name = tbl.subarray(pos, end).toString('ascii'); pos = end + 1;
      this.entries.set(name.toLowerCase(), { name, off, sz });
    }
  }
  read(name) {
    const e = this.entries.get(name.toLowerCase());
    if (!e) return null;
    const buf = Buffer.alloc(e.sz);
    fs.readSync(this.fd, buf, 0, e.sz, e.off);
    return unpack(buf);
  }
  close() { fs.closeSync(this.fd); }
}

function parseManifest(buf, stream) {
  const count = buf.readUInt32LE(16);
  const refsBase = 52 + count * 48;
  const namesBase = refsBase + buf.readUInt32LE(36) + buf.readUInt32LE(40);
  const rows = [];
  let offset = 8, relo = 8, imp = 8;
  for (let i = 0; i < count; i++) {
    const p = 52 + i * 48;
    const type = buf.readUInt32LE(p), inst = buf.readUInt32LE(p + 4);
    const typeHash = buf.readUInt32LE(p + 8), instHash = buf.readUInt32LE(p + 12);
    const refOff = buf.readUInt32LE(p + 16), refCnt = buf.readUInt32LE(p + 20);
    const nameOff = buf.readUInt32LE(p + 24);
    const sz = buf.readUInt32LE(p + 32), rsz = buf.readUInt32LE(p + 36), isz = buf.readUInt32LE(p + 40);
    const s = namesBase + nameOff, e = buf.indexOf(0, s);
    const name = buf.subarray(s, e).toString('utf8');
    const references = [];
    for (let j = 0; j < refCnt; j++) {
      references.push([buf.readUInt32LE(refsBase + refOff + j * 8), buf.readUInt32LE(refsBase + refOff + j * 8 + 4)]);
    }
    rows.push({ name, stream, type, inst, typeHash, instHash, offset, sz, relo, rsz, imp, isz, references });
    offset += sz; relo += rsz; imp += isz;
  }
  return rows;
}

// ---------- DDS Decoder ----------
function rgb565(c) {
  return [Math.round(((c >> 11) & 31) * 255 / 31), Math.round(((c >> 5) & 63) * 255 / 63), Math.round((c & 31) * 255 / 31)];
}

function decodeDDS(dds) {
  if (dds.subarray(0, 4).toString('ascii') !== 'DDS ') throw new Error('Invalid DDS magic');
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const pfFlags = dds.readUInt32LE(80), fourCC = dds.subarray(84, 88).toString('ascii'), rgbBits = dds.readUInt32LE(88);
  const rgba = new Uint8Array(w * h * 4), src = dds.subarray(128);

  if ((pfFlags & 0x4) && (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5')) {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2), blockBytes = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
      const alphas = new Uint8Array(16).fill(255);
      let cp = p;
      if (fourCC === 'DXT3') {
        for (let i = 0; i < 8; i++) { const byte = src[p + i]; alphas[i * 2] = (byte & 0xf) * 17; alphas[i * 2 + 1] = (byte >> 4) * 17; }
        cp = p + 8;
      } else if (fourCC === 'DXT5') {
        const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) { for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7); }
        else { for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5); lut[6] = 0; lut[7] = 255; }
        let bits = BigInt(src[p + 2]) | (BigInt(src[p + 3]) << 8n) | (BigInt(src[p + 4]) << 16n)
          | (BigInt(src[p + 5]) << 24n) | (BigInt(src[p + 6]) << 32n) | (BigInt(src[p + 7]) << 40n);
        for (let i = 0; i < 16; i++) alphas[i] = lut[Number((bits >> BigInt(i * 3)) & 7n)];
        cp = p + 8;
      }
      const c0 = src.readUInt16LE(cp), c1 = src.readUInt16LE(cp + 2), bits = src.readUInt32LE(cp + 4);
      const col0 = rgb565(c0), col1 = rgb565(c1);
      const cols = [col0, col1, [0, 0, 0], [0, 0, 0]];
      let dxt1Alpha = false;
      if (fourCC === 'DXT1' && c0 <= c1) {
        dxt1Alpha = true;
        cols[2] = [(col0[0] + col1[0]) >> 1, (col0[1] + col1[1]) >> 1, (col0[2] + col1[2]) >> 1];
      } else {
        cols[2] = [Math.round((2 * col0[0] + col1[0]) / 3), Math.round((2 * col0[1] + col1[1]) / 3), Math.round((2 * col0[2] + col1[2]) / 3)];
        cols[3] = [Math.round((col0[0] + 2 * col1[0]) / 3), Math.round((col0[1] + 2 * col1[1]) / 3), Math.round((col0[2] + 2 * col1[2]) / 3)];
      }
      for (let py = 0; py < 4; py++) {
        const y = by * 4 + py; if (y >= h) continue;
        for (let px = 0; px < 4; px++) {
          const x = bx * 4 + px; if (x >= w) continue;
          const idx = py * 4 + px, ci = (bits >> (idx * 2)) & 3, dst = (y * w + x) * 4;
          rgba[dst] = cols[ci][0]; rgba[dst + 1] = cols[ci][1]; rgba[dst + 2] = cols[ci][2];
          rgba[dst + 3] = (dxt1Alpha && ci === 3) ? 0 : alphas[idx];
        }
      }
      p += blockBytes;
    }
    return { width: w, height: h, rgba };
  }
  if (rgbBits === 32) {
    const isBgra = (dds.readUInt32LE(92) === 0x00ff0000);
    for (let i = 0; i < w * h; i++) {
      const s = i * 4, d = i * 4;
      rgba[d] = isBgra ? src[s + 2] : src[s]; rgba[d + 1] = src[s + 1]; rgba[d + 2] = isBgra ? src[s] : src[s + 2]; rgba[d + 3] = src[s + 3];
    }
    return { width: w, height: h, rgba };
  }
  throw new Error(`Unsupported DDS format: fourCC=${fourCC} rgbBits=${rgbBits}`);
}

function cropRgba(img, x, y, w, h) {
  const out = new Uint8Array(w * h * 4);
  for (let row = 0; row < h; row++) {
    const srcOff = ((y + row) * img.width + x) * 4;
    out.set(img.rgba.subarray(srcOff, srcOff + w * 4), row * w * 4);
  }
  return out;
}

// ---------- Math & SAGE Helpers ----------
const cv = v => [v[0], v[2], -v[1]];
function rotate(q, v) {
  const [x, y, z, w] = q, [a, b, c] = v;
  const u = 2 * (y * c - z * b), vv = 2 * (z * a - x * c), t = 2 * (x * b - y * a);
  return [a + w * u + y * t - z * vv, b + w * vv + z * u - x * t, c + w * t + x * vv - y * u];
}
function mul(a, b) {
  const [x, y, z, w] = a, [X, Y, Z, W] = b;
  return [
    w * X + x * W + y * Z - z * Y,
    w * Y - x * Z + y * W + z * X,
    w * Z + x * Y - y * X + z * W,
    w * W - x * X - y * Y - z * Z,
  ];
}
function poid(s) {
  const b = Buffer.from(s.toLowerCase(), 'utf8');
  let h = b.length >>> 0, p = 0;
  while (p + 4 <= b.length) {
    h = (h + b.readUInt16LE(p)) >>> 0;
    const tmp = (((b.readUInt16LE(p + 2) ^ ((h << 5) >>> 0)) << 11) >>> 0);
    h = (h ^ tmp) >>> 0;
    h = (h + (h >>> 11)) >>> 0;
    p += 4;
  }
  const rem = b.length - p;
  if (rem === 1) {
    h = (h + b[p]) >>> 0; h = (h ^ ((h << 10) >>> 0)) >>> 0; h = (h + (h >>> 1)) >>> 0;
  } else if (rem >= 2) {
    h = (h + b.readUInt16LE(p)) >>> 0;
    if (rem === 2) { h = (h ^ ((h << 11) >>> 0)) >>> 0; h = (h + (h >>> 17)) >>> 0; }
    else { h = (h ^ (((h ^ ((b[p + 2] << 2) >>> 0)) << 16) >>> 0)) >>> 0; h = (h + (h >>> 11)) >>> 0; }
  }
  h = (h ^ ((h << 3) >>> 0)) >>> 0; h = (h + (h >>> 5)) >>> 0; h = (h ^ ((h << 2) >>> 0)) >>> 0;
  h = (h + (h >>> 15)) >>> 0; h = (h ^ ((h << 10) >>> 0)) >>> 0;
  return h.toString(16).padStart(8, '0');
}

function decodeDelta(ch, frames) {
  let value = ch.initial.slice();
  const result = [value.slice()];
  const data = ch.compressed_values;
  let p = 0;
  const bits = ch.num_bits, size = ch.vector_length;
  const blocks = Math.floor((ch.num_frames + 15) / 16);
  for (let blk = 0; blk < blocks; blk++) {
    const vectors = [];
    for (let axis = 0; axis < size; axis++) {
      const index = data[p++];
      const scale = (index < 16 ? Math.pow(10, index - 8) : 1 - Math.sin(((index - 16) / 240) * Math.PI / 2)) * ch.scale;
      const deltas = [];
      const len = bits * 2;
      if (bits === 8) {
        for (let i = 0; i < len; i++) { const bv = data[p++]; deltas.push(((bv > 127 ? bv - 256 : bv) / 16) * scale); }
      } else {
        for (let i = 0; i < len; i++) {
          const bv = data[p++], lo = bv & 15, hi = bv >> 4;
          deltas.push((lo > 7 ? lo - 16 : lo) * scale);
          deltas.push((hi > 7 ? hi - 16 : hi) * scale);
        }
      }
      vectors.push(deltas);
    }
    for (let f = 0; f < 16; f++) {
      value = value.map((v, i) => v + vectors[i][f]);
      if (size === 4) {
        const len = Math.hypot(value[0], value[1], value[2], value[3]);
        if (len > 1e-6) value = value.map(v => v / len);
      }
      result.push(value.slice());
    }
  }
  return result.slice(0, frames);
}

function parseWavInfo(buf) {
  const channels = buf.readUInt16LE(22), sampleRate = buf.readUInt32LE(24), bitsPerSample = buf.readUInt16LE(34);
  let pos = 12, dataSize = 0;
  while (pos + 8 <= buf.length) {
    const id = buf.subarray(pos, pos + 4).toString('ascii'), sz = buf.readUInt32LE(pos + 4);
    if (id === 'data') { dataSize = sz; break; }
    pos += 8 + sz + (sz & 1);
  }
  return { sampleRate, channels, durMs: Math.round((1000 * (dataSize / (channels * (bitsPerSample / 8)))) / sampleRate) };
}

// ---------- Main Extraction ----------
fs.mkdirSync(REF_OUT, { recursive: true });
fs.mkdirSync(ASSET_OUT, { recursive: true });

console.log('Opening C&C4 BIG archives...');
const staticBig = new BigArchive(path.join(GAME_DATA, 'StaticStream.big'));
const globalBig = new BigArchive(path.join(GAME_DATA, 'GlobalStream.big'));
const audioBig = new BigArchive(path.join(GAME_DATA, 'EnglishAudio.big'));

const streams = {
  static: { big: staticBig, rows: parseManifest(staticBig.read('data\\static.manifest'), 'static'), bin: staticBig.read('data\\static.bin') },
  global: { big: globalBig, rows: parseManifest(globalBig.read('data\\global.manifest'), 'global'), bin: globalBig.read('data\\global.bin') },
  audio: { big: audioBig, rows: parseManifest(audioBig.read('data\\audio.manifest'), 'audio'), bin: audioBig.read('data\\audio.bin') },
};

const allRows = [...streams.static.rows, ...streams.global.rows, ...streams.audio.rows];
const byName = new Map(allRows.map(r => [r.name.toLowerCase(), r]));
const byId = new Map(allRows.map(r => [`${r.type}:${r.inst}`, r]));
if (process.argv.includes('--list-assets')) {
  const needle = process.argv[process.argv.indexOf('--list-assets') + 1];
  if (!needle || needle.startsWith('--')) throw new Error('--list-assets requires a name');
  for (const row of allRows.filter(r => r.name.toLowerCase().includes(needle.toLowerCase()))) {
    console.log(row.name, row.references.map(([type, inst]) => byId.get(type + ':' + inst)?.name).filter(Boolean).join(', '));
  }
  staticBig.close(); globalBig.close(); audioBig.close();
  process.exit(0);
}
const rawBin = r => streams[r.stream].bin.subarray(r.offset, r.offset + r.sz);
const cdataBuf = r => {
  const key = `data\\${r.stream}\\cdata\\${r.type.toString(16).padStart(8, '0')}.${r.typeHash.toString(16).padStart(8, '0')}.${r.inst.toString(16).padStart(8, '0')}.${r.instHash.toString(16).padStart(8, '0')}.cdata`;
  return streams[r.stream].big.read(key);
};

const texCache = new Map();
function getTextureRgba(texRow) {
  if (texCache.has(texRow.name)) return texCache.get(texRow.name);
  let b = rawBin(texRow);
  let ddsOff = b.indexOf(Buffer.from('DDS '));
  let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(texRow);
  if (!dds) throw new Error('Missing DDS for ' + texRow.name);
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  texCache.set(texRow.name, img);
  return img;
}

function saveTexturePng(texRow, outPath) {
  const img = getTextureRgba(texRow);
  fs.writeFileSync(outPath, encodePng(img.width, img.height, img.rgba));
}

function extractIcon(iconName, outPath) {
  const row = byName.get(('PackedTextureImage:' + iconName).toLowerCase());
  if (!row) throw new Error('Icon not found: ' + iconName);
  const b = rawBin(row);
  const w = b.readUInt32LE(8), h = b.readUInt32LE(12), x = b.readUInt32LE(16), y = b.readUInt32LE(20);
  const atlas = byId.get(`${row.references[0][0]}:${row.references[0][1]}`);
  fs.writeFileSync(outPath, encodePng(w, h, cropRgba(getTextureRgba(atlas), x, y, w, h)));
}

const miningOnly = process.argv.includes('--mining-only');
const miningTargets = [
  {
    id: 'C4GDI_MINING_STATION', xml: path.join(XML_ROOT, '../Neutral/Structures/ResourceStructure.xml'),
    container: 'TB_PRSTRUCTURE_SKN', skeleton: 'TB_PRSTRUCTURE_SKL', animPrefix: 'TB_PRSTRUCTURE_',
    icon: 'Portrait_ResourceStructure', skipSubmeshes: [/\.PLANE/i], keepAnims: [], audio: {},
  },
  {
    id: 'C4GDI_MINING_DRONE', xml: path.join(XML_ROOT, 'PlayerPowers/Units/GDIScoutDrone.xml'),
    container: 'GDIAIRCRAFTZ', skeleton: 'GDIAIRCRAFTZ', animPrefix: 'GDIAIRCRAFTZ_',
    skipSubmeshes: [], keepAnims: [], audio: {},
  },
];
if (!miningOnly) extractIcon('AiSlotIconGDI', path.join(ASSET_OUT, 'gdi_emblem.png'));

// Rich bone-name dictionary from XMLs + explicit common suffixes
const boneNames = new Map();
function addWord(w) {
  const h = poid(w);
  if (!boneNames.has(h)) boneNames.set(h, w);
}
for (const common of [
  'ROOTTRANSFORM', 'TURRET', 'B_TURRET', 'TURRET_PITCH', 'BONE_TURRET', 'B_TILT', 'B_RADAR',
  'FXWEAPON', 'FXWEAPON01', 'FXWEAPON02', 'FX_WEAPON', 'FX_WEAPON01', 'FX_WEAPON02', 'FX_WEAPON03',
  'FX_WEAPON04', 'FX_WEAPON05', 'FX_WEAPON06', 'FX_WEAPON07', 'FX_WEAPON08',
  'FX_CON01', 'FX_CON02', 'FX_LFAN', 'FX_RFAN', 'FXMG01', 'FXMG02', 'FXAA01', 'FXAA02',
  'B_WEAPONA_FX', 'BARREL', 'BARREL01', 'BARREL02', 'GH_PITCH', 'PITCH', 'PITCH01', 'PITCH02',
  'TIRE01', 'TIRE02', 'TIRE03', 'TIRE04', 'TIRE05', 'TIRE06', 'TIRE07', 'TIRE08',
  'GP_TYRE_01', 'GP_TYRE_02', 'GP_TYRE_03', 'GP_TYRE_04',
  'VF_CANN3', 'VF_CANN5', 'CHASSIS', 'BODY', 'HEAD', 'TORSO', 'PELVIS',
]) addWord(common);

function scanXmlWords(dir) {
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const fp = path.join(dir, ent.name);
    if (ent.isDirectory()) scanXmlWords(fp);
    else if (ent.name.endsWith('.xml')) {
      const txt = fs.readFileSync(fp, 'utf8');
      for (const m of txt.matchAll(/[A-Za-z][A-Za-z0-9_]{1,40}/g)) {
        addWord(m[0]);
        for (let n = 1; n <= 8; n++) { addWord(m[0] + n); addWord(m[0] + '0' + n); }
      }
    }
  }
}
scanXmlWords(XML_ROOT);

const audioCatalog = { specs: {}, entries: {} };
const summary = [];

function collectAnimations(t) {
  const xml = fs.readFileSync(t.xml, 'utf8').replace(/<!--[\s\S]*?-->/g, '');
  const referenced = new Set(Array.from(xml.matchAll(/\bAnimationName\s*=\s*"([^"]+)"/gi), m => m[1].toUpperCase()));
  const clips = {};
  for (const row of streams.static.rows) {
    if (!row.name.startsWith('W3DAnimation:')) continue;
    const animName = row.name.split(':')[1];
    if (!animName.toUpperCase().startsWith(t.animPrefix.toUpperCase())) continue;
    if (t.id === 'C4GDI_MINING_STATION' && /_FX_/i.test(animName)) continue;
    if (!referenced.has(animName.toUpperCase()) && !t.keepAnims.some(re => re.test(animName))) continue;
    const ab = rawBin(row);
    const hierIdx = ab.readUInt32LE(4), nframes = ab.readUInt32LE(8), fps = ab.readUInt32LE(12), chCnt = ab.readUInt32LE(16), chPtr = ab.readUInt32LE(20);
    const hierRef = byId.get(`${row.references[hierIdx - 1][0]}:${row.references[hierIdx - 1][1]}`);
    if (!hierRef || hierRef.name.split(':')[1].toUpperCase() !== t.skeleton.toUpperCase()) continue;
    const channels = [];
    const typeNames = ['XTranslation', 'YTranslation', 'ZTranslation', 'Orientation', 'Visibility'];
    for (let ci = 0; ci < chCnt; ci++) {
      const p = chCnt > 1 ? ab.readUInt32LE(chPtr + ci * 4) : ab.readUInt32LE(chPtr);
      const typ = ab.readUInt32LE(p), kind = ab.readUInt32LE(p + 4), padded = ab.readUInt32LE(p + 8), vecLen = ab.readUInt32LE(p + 12), pivot = ab.readUInt32LE(p + 16);
      if (kind > 4) continue;
      let framesArr = null;
      if (typ === 0x77f97305) {
        const scale = ab.readFloatLE(p + 20);
        const initCnt = ab.readUInt32LE(p + 24), initPtr = ab.readUInt32LE(p + 28);
        const bits = ab.readUInt32LE(p + 32), compCnt = ab.readUInt32LE(p + 36), compPtr = ab.readUInt32LE(p + 40);
        const initial = [];
        for (let k = 0; k < initCnt; k++) initial.push(ab.readFloatLE(initPtr + k * 4));
        framesArr = decodeDelta({ num_frames: padded, vector_length: vecLen, scale, initial, num_bits: bits, compressed_values: ab.subarray(compPtr, compPtr + compCnt) }, nframes);
      } else if (typ === 0x60d8cf69) {
        // AnimationChannelTimecoded (AssetTypeW3D.xsd): FrameAndBinaryFlag (bit15 = BinaryMove step) + Values
        const kc = ab.readUInt32LE(p + 20), kp = ab.readUInt32LE(p + 24), vc = ab.readUInt32LE(p + 28), vp = ab.readUInt32LE(p + 32);
        const keys = [], vals = [];
        for (let k = 0; k < kc; k++) keys.push(ab.readUInt16LE(kp + k * 2));
        for (let k = 0; k < vc; k++) vals.push(ab.readFloatLE(vp + k * 4));
        const slerpQuat = (a, b, t) => {
          let bx = b[0], by = b[1], bz = b[2], bw = b[3];
          let dot = a[0] * bx + a[1] * by + a[2] * bz + a[3] * bw;
          if (dot < 0) { dot = -dot; bx = -bx; by = -by; bz = -bz; bw = -bw; }
          let s0, s1;
          if (dot > 0.9995) { s0 = 1 - t; s1 = t; }
          else { const th = Math.acos(Math.min(1, dot)), sn = Math.sin(th); s0 = Math.sin((1 - t) * th) / sn; s1 = Math.sin(t * th) / sn; }
          const out = [s0 * a[0] + s1 * bx, s0 * a[1] + s1 * by, s0 * a[2] + s1 * bz, s0 * a[3] + s1 * bw];
          const nrm = Math.hypot(out[0], out[1], out[2], out[3]) || 1;
          return out.map(v => v / nrm);
        };
        framesArr = [];
        for (let f = 0; f < nframes; f++) {
          let ki = 0;
          for (let j = keys.length - 1; j >= 0; j--) { if ((keys[j] & 0x7fff) <= f) { ki = j; break; } }
          const f0 = keys[ki] & 0x7fff;
          const v0 = vals.slice(ki * vecLen, (ki + 1) * vecLen);
          if (ki + 1 < keys.length) {
            const rawNext = keys[ki + 1];
            const binaryMove = (rawNext & 0x8000) !== 0;
            const f1 = rawNext & 0x7fff;
            if (!binaryMove && f1 > f0 && f > f0) {
              const t = (f - f0) / (f1 - f0);
              const v1 = vals.slice((ki + 1) * vecLen, (ki + 2) * vecLen);
              if (vecLen === 4) framesArr.push(slerpQuat(v0, v1, t));
              else framesArr.push(v0.map((a, idx) => a + (v1[idx] - a) * t));
              continue;
            }
          }
          framesArr.push(v0);
        }
      }
      if (!framesArr) continue;
      channels.push({
        bone: pivot,
        type: typeNames[kind],
        frames: vecLen > 1 ? framesArr.map(v => v.map(x => Number(x.toFixed(5)))) : framesArr.map(v => Number(v[0].toFixed(5))),
      });
    }
    let key = animName.toUpperCase().replace(t.animPrefix.toUpperCase(), '');
    if (key === 'UT1_IDLA' || key === 'UT1_AIDA') key = 'IDLA';
    if (key === 'UT2_AIDA') key = 'UT2_IDLA';
    if (key === 'UT3_AIDA') key = 'UT3_IDLA';
    if (key === 'T1_BLDA') key = 'BLDA';
    clips[key] = { fps, frames: nframes, channels };
  }
  return clips;
}

if (process.argv.includes('--animations-only')) {
  for (const target of TARGETS) {
    const dest = path.join(ASSET_OUT, target.id, 'animations.json');
    const updated = JSON.stringify(collectAnimations(target));
    if (fs.readFileSync(dest, 'utf8') !== updated) {
      fs.writeFileSync(dest, updated);
      console.log('Updated animations:', target.id);
    }
  }
  staticBig.close();
  globalBig.close();
  audioBig.close();
  process.exit(0);
}

const mastodon = TARGETS.find(t => t.id === 'C4GDI_MASTODON');
const deathRig = { ...mastodon, container: 'GUVEHICLEL_DIEA', skeleton: 'GUVEHICLEL_DIEA', dmgTexture: '', filePrefix: 'death_' };
const deathOnly = process.argv.includes('--death-rig-only');
for (const t of miningOnly ? miningTargets : deathOnly ? [deathRig] : [...TARGETS, ...miningTargets, deathRig]) {
  const unitOut = path.join(ASSET_OUT, t.id);
  fs.mkdirSync(unitOut, { recursive: true });

  // 1. Skeleton
  const sklRow = byName.get(('W3DHierarchy:' + t.skeleton).toLowerCase());
  const sb = rawBin(sklRow);
  const boneCount = sb.readUInt32LE(4), bonePtr = sb.readUInt32LE(8);
  const bones = [], poses = [];
  for (let i = 0; i < boneCount; i++) {
    const p = bonePtr + i * 100;
    const hash = sb.readUInt32LE(p).toString(16).padStart(8, '0');
    const parent = sb.readInt32LE(p + 4);
    let tr = [sb.readFloatLE(p + 8), sb.readFloatLE(p + 12), sb.readFloatLE(p + 16)];
    let rq = [sb.readFloatLE(p + 20), sb.readFloatLE(p + 24), sb.readFloatLE(p + 28), sb.readFloatLE(p + 32)];
    bones.push({ name: boneNames.get(hash) || ('bone_' + hash), position: cv(tr), rotation: [...cv(rq.slice(0, 3)), rq[3]], parent });
    if (parent >= 0) {
      const [pt, pq] = poses[parent];
      const rt = rotate(pq, tr);
      tr = [pt[0] + rt[0], pt[1] + rt[1], pt[2] + rt[2]];
      rq = mul(pq, rq);
    }
    poses.push([tr, rq]);
  }

  // 2. Meshes
  const contRow = byName.get(('W3DContainer:' + t.container).toLowerCase());
  const cb = rawBin(contRow);
  const subCnt = cb.readUInt32LE(8), subPtr = cb.readUInt32LE(12);
  const meshes = [], savedTextures = new Set();

  for (let i = 0; i < subCnt; i++) {
    const boneIdx = cb.readUInt32LE(subPtr + i * 16);
    const refIdx = cb.readUInt32LE(subPtr + i * 16 + 12);
    const refPair = contRow.references[refIdx - 1];
    if (!refPair) continue;
    const subRow = byId.get(`${refPair[0]}:${refPair[1]}`);
    if (!subRow || !subRow.name.startsWith('W3DMesh:')) continue;
    const meshId = subRow.name.split(':')[1];
    if (t.skipSubmeshes.some(re => re.test(meshId))) continue;

    const mb = rawBin(subRow);
    const vptr = mb.readUInt32LE(4);
    const n = mb.readUInt32LE(vptr), stride = mb.readUInt32LE(vptr + 4), start = mb.readUInt32LE(vptr + 8);
    const ds = mb.readUInt32LE(vptr + 12), dp = mb.readUInt32LE(vptr + 16);
    const nb = mb.readUInt32LE(vptr + 20), bp = mb.readUInt32LE(vptr + 24);
    const decl = mb.subarray(dp, dp + ds).toString('ascii').replace(/\0+$/, '');
    const fields = {};
    for (const part of decl.trim().split(/\s+/)) {
      const [k, oHex, fmt] = part.split(':');
      fields[k] = { offset: parseInt(oHex, 16), fmt };
    }
    const palette = [];
    for (let j = 0; j < nb; j++) palette.push(mb.readUInt16LE(bp + j * 2));

    const verts = [], normals = [], uv = [], uv2 = [], colors = [], joints = [], weights = [];
    for (let vi = 0; vi < n; vi++) {
      const base = start + vi * stride;
      const readVec = (key, def) => {
        const f = fields[key]; if (!f) return def;
        const cnt = parseInt(f.fmt, 10), out = [];
        for (let a = 0; a < cnt; a++) out.push(mb.readFloatLE(base + f.offset + a * 4));
        return out;
      };
      const readU8x4 = (key, def) => {
        const f = fields[key]; if (!f) return def;
        return [mb[base + f.offset], mb[base + f.offset + 1], mb[base + f.offset + 2], mb[base + f.offset + 3]];
      };
      const p0 = readVec('p0', [0, 0, 0]), n0 = readVec('n0', [0, 0, 1]);
      const t0 = readVec('t0', [0, 0]), t1 = fields.t1 ? readVec('t1', t0) : t0;
      const c0 = fields.c0 ? readU8x4('c0', [255, 255, 255, 255]) : null;
      const i0 = fields.i0 ? readU8x4('i0', [0, 0, 0, 0]) : [0, 0, 0, 0];
      let w0 = fields.w0 ? (fields.w0.fmt.endsWith('f32') ? readVec('w0', [1, 0, 0, 0]) : readU8x4('w0', [255, 0, 0, 0])) : [1, 0, 0, 0];
      while (w0.length < 4) w0.push(0);
      let total = w0[0] + w0[1] + w0[2] + w0[3];
      if (total <= 0) { w0 = [1, 0, 0, 0]; total = 1; }

      const pos = [0, 0, 0], nrm = [0, 0, 0];
      for (let j = 0; j < 4; j++) {
        const w = w0[j];
        const k = w > 0 ? (palette.length ? (palette[i0[j]] ?? boneIdx) : boneIdx) : 0;
        joints.push(k); weights.push(w / total);
        if (w <= 0) continue;
        const [bt, bq] = poses[k] || [[0, 0, 0], [0, 0, 0, 1]];
        const rv = rotate(bq, fields['p' + j] ? readVec('p' + j, p0) : p0);
        const rn = rotate(bq, fields['n' + j] ? readVec('n' + j, n0) : n0);
        const frac = w / total;
        pos[0] += (bt[0] + rv[0]) * frac; pos[1] += (bt[1] + rv[1]) * frac; pos[2] += (bt[2] + rv[2]) * frac;
        nrm[0] += rn[0] * frac; nrm[1] += rn[1] * frac; nrm[2] += rn[2] * frac;
      }
      const cp = cv(pos), cn = cv(nrm);
      verts.push(Number(cp[0].toFixed(4)), Number(cp[1].toFixed(4)), Number(cp[2].toFixed(4)));
      normals.push(Number(cn[0].toFixed(4)), Number(cn[1].toFixed(4)), Number(cn[2].toFixed(4)));
      uv.push(Number(t0[0].toFixed(5)), Number(t0[1].toFixed(5)));
      uv2.push(Number(t1[0].toFixed(5)), Number(t1[1].toFixed(5)));
      if (c0) colors.push(c0);
    }

    const triCount = mb.readUInt32LE(52), triPtr = mb.readUInt32LE(56), indices = [];
    for (let ti = 0; ti < triCount; ti++) {
      const tOff = mb.readUInt32LE(triPtr + ti * 24 + 4);
      indices.push(mb.readUInt32LE(tOff), mb.readUInt32LE(tOff + 4), mb.readUInt32LE(tOff + 8));
    }

    const sl = mb.readUInt32LE(60), sp = mb.readUInt32LE(64);
    const tl = mb.readUInt32LE(68), tp = mb.readUInt32LE(72);
    const cc = mb.readUInt32LE(76), cp = mb.readUInt32LE(80);
    const shader = mb.subarray(sp, sp + sl).toString('ascii').replace(/\0+$/, '');
    const technique = mb.subarray(tp, tp + tl).toString('ascii').replace(/\0+$/, '');
    const mRefs = subRow.references.map(k => byId.get(`${k[0]}:${k[1]}`));
    const constants = {}, material = {};
    for (let ci = 0; ci < cc; ci++) {
      const ptr = cc > 1 ? mb.readUInt32LE(cp + ci * 4) : mb.readUInt32LE(cp);
      const typ = mb.readUInt32LE(ptr), nl = mb.readUInt32LE(ptr + 4), np = mb.readUInt32LE(ptr + 8);
      const key = mb.subarray(np, np + nl).toString('ascii').replace(/\0+$/, '');
      if (typ === 0xa59096a6) {
        const idx = mb.readUInt32LE(ptr + 12), refObj = mRefs[idx - 1];
        if (refObj && refObj.name.startsWith('Texture:')) {
          const pngFile = refObj.name.split(':')[1] + '.png';
          if (!savedTextures.has(pngFile)) {
            if (!fs.existsSync(path.join(unitOut, pngFile))) saveTexturePng(refObj, path.join(unitOut, pngFile));
            savedTextures.add(pngFile);
          }
          material[key] = pngFile;
          constants[key] = { import_index: idx, asset: refObj.name };
        }
      } else if (typ === 0xdf08df25) {
        const len = mb.readUInt32LE(ptr + 12), off = mb.readUInt32LE(ptr + 16), arr = [];
        for (let fi = 0; fi < len; fi++) arr.push(mb.readFloatLE(off + fi * 4));
        constants[key] = arr;
      } else if (typ === 0x89181982) constants[key] = mb.readInt32LE(ptr + 12);
      else if (typ === 0xa3f84c3d) constants[key] = Boolean(mb[ptr + 12]);
    }
    const tech_tier = /\.TECH3$/i.test(meshId) ? 3 : ((/\.TECH2$/i.test(meshId) || /_UPG$/i.test(meshId) || /\.UPGRADE$/i.test(meshId) || /_UPGRADE$/i.test(meshId)) ? 2 : 1);
    meshes.push({ name: meshId, tech_tier, vertices: verts, normals, uv, uv2, colors, bones: joints, weights, indices, material, native_material: { shader, technique, constants } });
  }

  const clips = collectAnimations(t);

  let damage_texture = '';
  if (t.dmgTexture) {
    let dmgObj = byName.get(('Texture:' + t.dmgTexture).toLowerCase());
    if (!dmgObj && t.dmgTexture.endsWith('_DMG')) {
      dmgObj = byName.get(('Texture:' + t.dmgTexture.replace(/_DMG$/, '_D')).toLowerCase());
    }
    if (dmgObj) {
      const dmgFile = dmgObj.name.split(':')[1] + '.png';
      saveTexturePng(dmgObj, path.join(unitOut, dmgFile));
      damage_texture = dmgFile;
    }
  }
  fs.writeFileSync(path.join(unitOut, (t.filePrefix || '') + 'skin.json'), JSON.stringify({ bones, meshes, damage_texture }));
  fs.writeFileSync(path.join(unitOut, (t.filePrefix || '') + 'animations.json'), JSON.stringify(clips));
  if (t.filePrefix) continue;

  // 4. Icon
  if (t.icon) {
    extractIcon(t.icon, path.join(unitOut, 'button.png'));
    fs.copyFileSync(path.join(unitOut, 'button.png'), path.join(unitOut, 'portrait.png'));
  }

  if (miningTargets.includes(t)) {
    console.log(t.id, meshes.length, 'meshes', Object.keys(clips));
    continue;
  }
  // 5. Full Audio Suite
  const snrDir = path.join(REF_OUT, 'snr', t.id);
  fs.mkdirSync(snrDir, { recursive: true });
  const unitVoices = {};
  for (const [slot, candidates] of Object.entries(t.audio)) {
    const audioFiles = [];
    const preferVoice = ['select', 'move', 'attack', 'created'].includes(slot) && !['C4GDI_GUARDIAN', 'C4GDI_MISSILE'].includes(t.id);
    for (const evName of candidates) {
      const startRow = byName.get(('AudioEvent:' + evName).toLowerCase()) || byName.get(('Multisound:' + evName).toLowerCase());
      if (!startRow) continue;
      // BFS (FIFO shift) so Multisound ref[0] (human voice) comes BEFORE ref[1] (mechanical servo layer)
      const queue = [startRow], seen = new Set(), collected = [];
      while (queue.length && collected.length < 16) {
        const cur = queue.shift();
        if (!cur || seen.has(cur.name)) continue;
        seen.add(cur.name);
        if (cur.name.startsWith('AudioFile:')) {
          // Guard against leaked Nod infantry select layers inside turret multisounds
          if (slot === 'select' && /NUEnlig|NUDevou/i.test(cur.name)) continue;
          // Guard against Nod building explosion sound inside GDI Crawler deploy multisound
          if (slot === 'deploy' && /dieExplo|NBLarge/i.test(cur.name)) continue;
          collected.push(cur);
        } else {
          for (const ref of cur.references) {
            const nxt = byId.get(`${ref[0]}:${ref[1]}`);
            if (nxt) queue.push(nxt);
          }
        }
      }
      if (preferVoice) {
        const voicesOnly = collected.filter(c => /voi/i.test(c.name));
        const pick = voicesOnly.length > 0 ? voicesOnly : collected;
        for (const af of pick.slice(0, 3)) audioFiles.push(af);
      } else {
        for (const af of collected.slice(0, 3)) audioFiles.push(af);
      }
      if (audioFiles.length > 0) break;
    }
    const soundKeys = [];
    for (const af of audioFiles) {
      const afName = af.name.split(':')[1];
      const safe = 'AudioFile_' + afName.replace(/[^\w.-]/g, '_');
      const soundKey = ('cnc4_' + afName).toLowerCase();
      const wavPath = path.join(unitOut, safe + '.wav');
      if (!fs.existsSync(wavPath)) {
        const hdr = rawBin(af), cd = cdataBuf(af);
        const hp = hdr.readUInt32LE(20), hl = hdr.readUInt32LE(24);
        let snrBuf = cd;
        if (hl > 0 && hp + hl <= hdr.length) {
          if (cd) fs.writeFileSync(path.join(snrDir, safe + '.sns'), cd);
          snrBuf = hdr.subarray(hp, hp + hl);
        }
        if (!snrBuf) continue;
        const snrPath = path.join(snrDir, safe + '.snr');
        fs.writeFileSync(snrPath, snrBuf);
        execFileSync(VGMSTREAM, ['-i', '-o', wavPath, snrPath], { stdio: 'pipe' });
      }
      const winfo = parseWavInfo(fs.readFileSync(wavPath));
      audioCatalog.entries[soundKey] = {
        file: `res://assets/cnc4/gdi/${t.id}/${safe}.wav`,
        sampleRate: winfo.sampleRate,
        channels: winfo.channels,
        durMs: winfo.durMs,
      };
      soundKeys.push(soundKey);
    }
    if (soundKeys.length) {
      const specName = `CNC4_${t.id}_${slot}`;
      unitVoices[slot] = specName;
      audioCatalog.specs[specName] = { sounds: soundKeys, volume: (slot === 'fire' || slot === 'impact') ? 90 : 88, priority: 10, loop: false };
    }
  }

  summary.push({
    id: t.id,
    bones: bones.length,
    meshes: meshes.map(m => `${m.name}(v=${m.vertices.length / 3},tri=${m.indices.length / 3})`),
    textures: [...savedTextures],
    clips: Object.keys(clips),
    voices: unitVoices,
    namedBones: bones.map(b => b.name).filter(n => !n.startsWith('bone_')),
  });
  console.log(`[OK] ${t.id}: clips=[${Object.keys(clips).join(',')}] voices=[${Object.keys(unitVoices).join(',')}] bones_named=${bones.filter(b=>!b.name.startsWith('bone_')).length}`);
}

// 6. Global Tech Tier icons & upgrade audio
if (deathOnly || miningOnly) {
  staticBig.close(); globalBig.close(); audioBig.close();
  process.exit(0);
}
const uiOut = path.join(ASSET_OUT, 'ui');
fs.mkdirSync(uiOut, { recursive: true });
for (const [iconName, outName] of [
  ['Button_UpgradeGDITechTier1', 'tech_t1.png'],
  ['Button_UpgradeGDITechTier2', 'tech_t2.png'],
  ['Button_UpgradeGDITechTier3', 'tech_t3.png'],
]) {
  try {
    extractIcon(iconName, path.join(uiOut, outName));
    console.log(`[OK] UI icon: ${iconName} -> ${outName}`);
  } catch (e) {
    console.log(`[WARN] UI icon missing: ${iconName}`);
  }
}
const uiAudioSpecs = {
  CNC4_TECH_UPGRADE: ['GDI_Generic_VehicleUpgrade', 'Upgrade_CompositeArmor'],
  CNC4_TECH_T2_EVA: ['UpgradeEngineer_UOTier2Tech', 'GDI_Generic_VehicleUpgrade'],
  CNC4_TECH_T3_EVA: ['UpgradeEngineer_UOTier3Tech', 'GDI_Generic_VehicleUpgrade'],
};
const uiSnrDir = path.join(REF_OUT, 'snr', 'ui');
fs.mkdirSync(uiSnrDir, { recursive: true });
for (const [specName, candidates] of Object.entries(uiAudioSpecs)) {
  const audioFiles = [];
  for (const evName of candidates) {
    const startRow = byName.get(('AudioEvent:' + evName).toLowerCase()) || byName.get(('Multisound:' + evName).toLowerCase());
    if (!startRow) continue;
    const queue = [startRow], seen = new Set();
    while (queue.length && audioFiles.length < 2) {
      const cur = queue.shift();
      if (!cur || seen.has(cur.name)) continue;
      seen.add(cur.name);
      if (cur.name.startsWith('AudioFile:')) audioFiles.push(cur);
      else for (const ref of cur.references) { const nxt = byId.get(`${ref[0]}:${ref[1]}`); if (nxt) queue.push(nxt); }
    }
    if (audioFiles.length) break;
  }
  const soundKeys = [];
  for (const af of audioFiles) {
    const afName = af.name.split(':')[1];
    const safe = 'AudioFile_' + afName.replace(/[^\w.-]/g, '_');
    const soundKey = ('cnc4_' + afName).toLowerCase();
    const wavPath = path.join(uiOut, safe + '.wav');
    if (!fs.existsSync(wavPath)) {
      const hdr = rawBin(af), cd = cdataBuf(af);
      const hp = hdr.readUInt32LE(20), hl = hdr.readUInt32LE(24);
      let snrBuf = cd;
      if (hl > 0 && hp + hl <= hdr.length) {
        if (cd) fs.writeFileSync(path.join(uiSnrDir, safe + '.sns'), cd);
        snrBuf = hdr.subarray(hp, hp + hl);
      }
      if (!snrBuf) continue;
      const snrPath = path.join(uiSnrDir, safe + '.snr');
      fs.writeFileSync(snrPath, snrBuf);
      execFileSync(VGMSTREAM, ['-i', '-o', wavPath, snrPath], { stdio: 'pipe' });
    }
    const winfo = parseWavInfo(fs.readFileSync(wavPath));
    audioCatalog.entries[soundKey] = {
      file: `res://assets/cnc4/gdi/ui/${safe}.wav`,
      sampleRate: winfo.sampleRate,
      channels: winfo.channels,
      durMs: winfo.durMs,
    };
    soundKeys.push(soundKey);
  }
  if (soundKeys.length) {
    audioCatalog.specs[specName] = { sounds: soundKeys, volume: 90, priority: 10, loop: false };
    console.log(`[OK] UI audio: ${specName} -> [${soundKeys.join(',')}]`);
  }
}

fs.writeFileSync(path.join(REF_OUT, 'extract_summary.json'), JSON.stringify({ summary, audioCatalog }, null, 2));
staticBig.close(); globalBig.close(); audioBig.close();
console.log('Done! Total audio entries:', Object.keys(audioCatalog.entries).length);
