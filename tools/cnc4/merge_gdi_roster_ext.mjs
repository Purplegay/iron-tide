import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const DATA_DIR = path.join(ROOT, 'iron_tide/data');
const GDI_JSON = path.join(DATA_DIR, 'cnc4_gdi.json');
const CMD_JSON = path.join(DATA_DIR, 'cnc4_commander.json');
const ECON_JSON = path.join(DATA_DIR, 'cross_economy.json');
const EXT_SUMMARY = path.join(ROOT, 'refs/cnc4-gdi/extract_summary_ext.json');
const XML_ROOT = path.join(ROOT, 'refs/ea-modding-support/Tiberian Twilight/Xml');

const extDoc = JSON.parse(fs.readFileSync(EXT_SUMMARY, 'utf8'));
const extById = new Map(extDoc.summary.map(s => [s.id, s]));
const gdi = JSON.parse(fs.readFileSync(GDI_JSON, 'utf8'));
const cmd = JSON.parse(fs.readFileSync(CMD_JSON, 'utf8'));
const econ = JSON.parse(fs.readFileSync(ECON_JSON, 'utf8'));

// Read GlobalData/LogicCommandSet.xml + GDI XML command sets
const cmdSets = new Map();
function scanCmdSets(dir) {
  if (!fs.existsSync(dir)) return;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) scanCmdSets(p);
    else if (e.name.endsWith('.xml')) {
      const txt = fs.readFileSync(p, 'utf8');
      for (const m of txt.matchAll(/<LogicCommandSet\b[^>]*id="([^"]+)"[^>]*>([\s\S]*?)<\/LogicCommandSet>/g)) {
        const cmds = [...m[2].matchAll(/<Cmd>([^<]+)<\/Cmd>/g)].map(x => x[1].trim());
        cmdSets.set(m[1], cmds);
      }
    }
  }
}
scanCmdSets(path.join(XML_ROOT, 'GlobalData'));
scanCmdSets(path.join(XML_ROOT, 'GDI'));

function safeFrameSize(id, scale, isStruct) {
  const s = extById.get(id);
  const r = s?.bbox?.radius3d || 40;
  // Project radius with generous margin for 3D ortho camera & selection outline
  const raw = Math.ceil((r * scale * 3.1 + (isStruct ? 48 : 36)) / 8) * 8;
  return Math.max(isStruct ? 136 : 84, Math.min(isStruct ? 264 : 208, raw));
}

const v = id => extById.get(id)?.voices || {};

const NEW_UNITS = [
  {
    id: 'C4GDI_ENGINEER', ea_id: 'GDIInfantryJ', econ_role: 'engineer',
    name: 'GDI 工程师', role: 'infantry', role_name: 'T1 工程维修步兵',
    cnc4_scale: 0.72, cost: 450, build_time: 8, hp: 180, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 74, radius: 9, sight: 500, tech_level: 1,
    built_at: 'C4GDI_CRAWLER',
    built_at_any: ['C4GDI_CRAWLER', 'C4GDI_CRAWLER_DEF', 'C4GDI_CRAWLER_SUP'],
    ra2_prereq: ['C4GDI_ANY_CRAWLER'],
    tags: ['infantry'], cnc4_cliff_climb: true, cnc4_engineer: true, cnc4_healer: true,
    detect_stealth: true,
    move: { speed: 74, speed_units: 4.8, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantryJRepairWeapon', damage: 24, range: 210, cooldown: 0.9,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_ENGINEER').fire || '', cnc4_fx: 'repair_beam',
      cnc4_category: 'LASER', cnc4_heal_weapon: true, can_fire_while_moving: false,
    },
    desc: 'C&C4 GDI 全系通用工程步兵：具备攀崖、反隐、远程维修友军与建筑、排雷及修复接管重型载具残骸能力。',
  },
  {
    id: 'C4GDI_DOZER', ea_id: 'GDIInfantryU', econ_role: 'engineer',
    name: '推土机工兵', role: 'infantry', role_name: 'T1 防御工程载具',
    cnc4_scale: 0.68, cost: 500, build_time: 8, hp: 260, armor: 'light', ra2_armor: 'light',
    cnc4_armor: 'light', speed: 78, radius: 13, sight: 500, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_engineer: true, cnc4_healer: true,
    move: { speed: 78, speed_units: 5.0, movement_zone: 'Normal', crushable: false },
    weapon: {
      name: 'GDIInfantryUHealWeapon', damage: 28, range: 170, cooldown: 0.85,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_DOZER').fire || '', cnc4_fx: 'repair_beam',
      cnc4_category: 'LASER', cnc4_heal_weapon: true, can_fire_while_moving: false,
    },
    desc: 'C&C4 GDI 防御系前线工兵：持续维修友军建筑与载具、接管战地残骸，按 Q 可在前沿布设 EMP 瘫痪地雷。',
  },
  {
    id: 'C4GDI_SPARTAN', ea_id: 'GDIVehicleY', econ_role: 'tank',
    name: '斯巴达坦克', role: 'vehicle', role_name: 'T1 残骸炮塔坦克',
    cnc4_scale: 0.64, cost: 850, build_time: 12, hp: 720, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'medium_ground', cnc4_directional_armor: true, cnc4_spawns_husk: true, cnc4_spartan_turret: true,
    speed: 92, radius: 20, sight: 520, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['vehicle'],
    move: { speed: 92, rot: 145, accel_time: 0.25, accelerates: true, turret: true, crusher: true, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleYCannon', damage: 76, range: 300, cooldown: 1.75,
      attack_type: 'cannon', projectile_speed: 1000, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_SPARTAN').fire || '', cnc4_fx: 'heavy_cannon',
      cnc4_category: 'CANNON', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 防御系主战坦克：被摧毁后会在原地自动展开一座固定防卫炮塔继续作战。',
  },
  {
    id: 'C4GDI_LANCER', ea_id: 'GDIInfantryT', econ_role: 'anti_vehicle',
    name: '区域枪骑兵', role: 'infantry', role_name: 'T1 反甲激光步兵',
    cnc4_scale: 0.72, cost: 420, build_time: 10, hp: 255, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 66, radius: 10, sight: 460, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_cliff_climb: true,
    move: { speed: 66, speed_units: 4.3, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantryTWeapon', damage: 52, range: 295, cooldown: 1.35,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_LANCER').fire || '', cnc4_fx: 'striker_laser',
      cnc4_category: 'LASER', can_fire_while_moving: false,
    },
    desc: 'C&C4 GDI 防御系反重甲激光步兵：可按 Q 原地架设高能聚焦平台，射程跃升至 380px 并强化激光穿透伤害。',
  },
  {
    id: 'C4GDI_ENFORCER', ea_id: 'GDIInfantryS', econ_role: 'infantry',
    name: '区域执法者', role: 'infantry', role_name: 'T1 突击步兵',
    cnc4_scale: 0.74, cost: 300, build_time: 8, hp: 240, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 72, radius: 9, sight: 500, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_cliff_climb: true,
    move: { speed: 72, speed_units: 4.7, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantrySWeaponA', damage: 11, range: 265, cooldown: 0.22,
      attack_type: 'bullet', projectile_speed: 1200, ra2_aa: false, ra2_ag: true, ra2_warhead: 'SA',
      report: v('C4GDI_ENFORCER').fire || '', cnc4_fx: 'mg_gun',
      cnc4_category: 'GUN', can_fire_while_moving: true,
      cnc4_clip: { size: 18, reload_mode: 'auto', clip_reload_time: 2.2, firing_duration: 0.16, draw_bar: true },
    },
    desc: 'C&C4 GDI 防御系 T1 前线突击步兵：速射突击步枪专克步兵与轻甲，具备攀崖、冲刺与手动快速换弹能力。',
  },
  {
    id: 'C4GDI_DEFENDER', ea_id: 'GDIInfantryO', econ_role: 'anti_vehicle',
    name: '区域防卫者', role: 'infantry', role_name: 'T1 防空导弹步兵',
    cnc4_scale: 0.74, cost: 340, build_time: 9, hp: 235, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 68, radius: 9, sight: 520, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_cliff_climb: true,
    move: { speed: 68, speed_units: 4.5, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantryOLauncher', damage: 46, range: 310, cooldown: 1.45,
      attack_type: 'missile', projectile_speed: 820, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_DEFENDER').fire || '', cnc4_fx: 'commando_rocket',
      cnc4_category: 'ROCKET', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 防御系 T1 防空反轻甲导弹步兵：可攀越崖壁抢占高地拦截敌方空军与突击轻甲。',
  },
  {
    id: 'C4GDI_RAIDER', ea_id: 'GDIInfantryV', econ_role: 'anti_vehicle',
    name: '区域突袭者', role: 'infantry', role_name: 'T2 声波爆破步兵',
    cnc4_scale: 0.76, cost: 580, build_time: 11, hp: 500, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 66, radius: 11, sight: 500, tech_level: 2,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_cliff_climb: true,
    move: { speed: 66, speed_units: 4.4, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantryVWeapon', damage: 88, aoe: 42, splash: 42, range: 290, cooldown: 1.7,
      attack_type: 'cannon', projectile_speed: 860, ra2_aa: true, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_RAIDER').fire || '', cnc4_fx: 'sonic_blast',
      cnc4_category: 'BLAST', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 防御系 T2 重型声波步兵：投射爆破声波弹专克建筑与集群目标，支持攀崖、冲刺与定向炸药包。',
  },
  {
    id: 'C4GDI_ARMADILLO', ea_id: 'GDIVehicleM', econ_role: 'support',
    name: '犰狳装甲运兵车', role: 'vehicle', role_name: 'T2 重型武装运兵车',
    cnc4_scale: 0.56, cost: 1350, build_time: 14, hp: 1600, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'heavy', cnc4_directional_armor: true,
    speed: 88, radius: 24, sight: 520, tech_level: 2,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['vehicle'],
    transport: { capacity: 5, open_topped: true },
    move: { speed: 88, rot: 130, accel_time: 0.25, accelerates: true, turret: true, crusher: true, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleMAutoCannon', damage: 18, range: 270, cooldown: 0.24,
      attack_type: 'bullet', projectile_speed: 1200, ra2_aa: false, ra2_ag: true, ra2_warhead: 'SA',
      report: v('C4GDI_ARMADILLO').fire || '', cnc4_fx: 'mg_gun',
      cnc4_category: 'GUN', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 防御系 T2 重型装甲运兵车：1600 HP 巨盾装甲，可搭载 5 名步兵对外开火并持续治疗车内乘员。',
  },
  {
    id: 'C4GDI_CAPTAIN', ea_id: 'GDIInfantryW', econ_role: 'commando',
    name: '区域队长', role: 'infantry', role_name: 'T3 轨道打击指挥官',
    cnc4_scale: 0.80, cost: 1300, build_time: 14, hp: 750, armor: 'light', ra2_armor: 'flak',
    cnc4_armor: 'light', speed: 74, radius: 12, sight: 540, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['infantry'], cnc4_cliff_climb: true,
    move: { speed: 74, speed_units: 4.9, movement_zone: 'Infantry', crushable: false },
    weapon: {
      name: 'GDIInfantryWIonCannonTargeter', damage: 165, aoe: 55, splash: 55, range: 390, cooldown: 2.35,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_CAPTAIN').fire || '', cnc4_fx: 'titan_laser',
      cnc4_category: 'LASER', can_fire_while_moving: false,
    },
    desc: 'C&C4 GDI 防御系 T3 精锐步兵指挥官：标记引导轨道微缩离子束轰击并附带 EMP 干扰，自带喷气跃迁与冲刺。',
  },
  {
    id: 'C4GDI_RHINO', ea_id: 'GDIVehicleAG', econ_role: 'artillery',
    name: '犀牛重型火炮', role: 'vehicle', role_name: 'T3 展开式震荡重炮',
    cnc4_scale: 0.56, cost: 1900, build_time: 16, hp: 2000, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'heavy', cnc4_directional_armor: true, cnc4_spawns_husk: true,
    speed: 62, radius: 28, sight: 750, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['vehicle'],
    move: { speed: 62, rot: 90, accel_time: 0.35, accelerates: true, turret: true, crusher: true, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleAGArtilleryWeapon', damage: 220, aoe: 95, splash: 95, range: 620, min_range: 140, cooldown: 3.4,
      attack_type: 'cannon', projectile_speed: 760, ra2_aa: false, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_RHINO').fire || '', cnc4_fx: 'sonic_heavy',
      cnc4_category: 'BLAST', can_fire_while_moving: false,
    },
    desc: 'C&C4 GDI 防御系 T3 超重型展开火炮：2000 HP 厚甲，按 Q 展开进入远程轰炸形态大幅提升射程与震荡范围，被毁遗留可接管残骸。',
  },
  {
    id: 'C4GDI_JUGGERNAUT', ea_id: 'GDIVehicleG', econ_role: 'artillery',
    name: '主宰者重炮机甲', role: 'vehicle', role_name: 'T3 三联远程火炮机甲',
    cnc4_scale: 0.68, cost: 1650, build_time: 13, hp: 1120, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'medium_ground', cnc4_directional_armor: true,
    speed: 74, radius: 24, sight: 780, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_DEF', ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    tags: ['vehicle'],
    move: { speed: 74, rot: 120, accel_time: 0.3, accelerates: true, turret: true, crusher: true, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleGArtillery', damage: 95, aoe: 62, splash: 62, range: 660, min_range: 130, cooldown: 0.35,
      attack_type: 'cannon', projectile_speed: 780, ra2_aa: false, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_JUGGERNAUT').fire || '', cnc4_fx: 'artillery_cannon',
      cnc4_category: 'BLAST', can_fire_while_moving: false,
      cnc4_clip: { size: 3, reload_mode: 'auto', clip_reload_time: 3.6, firing_duration: 0.35, draw_bar: true },
    },
    desc: 'C&C4 GDI 防御系 T3 经典三联自行火炮机甲：660px 超远程三发爆破齐射，按 Q 可向目标区抛射粘性震荡雷。',
  },
  // ---- Support Units (10) ----
  {
    id: 'C4GDI_SHEPPARD', ea_id: 'GDIVehicleAH', econ_role: 'tank',
    name: '牧羊人轻型坦克', role: 'vehicle', role_name: 'T1 支援护卫坦克',
    cnc4_scale: 0.66, cost: 800, build_time: 11, hp: 660, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'medium_ground', cnc4_directional_armor: true, cnc4_dodge_aura: 0.20,
    speed: 98, radius: 20, sight: 520, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['vehicle'],
    move: { speed: 98, rot: 170, accel_time: 0.22, accelerates: true, turret: true, crusher: true, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleAHPrimary', damage: 72, range: 310, cooldown: 1.65,
      attack_type: 'cannon', projectile_speed: 1020, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_SHEPPARD').fire || '', cnc4_fx: 'heavy_cannon',
      cnc4_category: 'CANNON', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T1 地面护卫坦克：机动反装甲主炮，并自带光环提升周围友军 20% 闪避率。',
  },
  {
    id: 'C4GDI_HURRICANE', ea_id: 'GDIAircraftC', econ_role: 'air',
    name: '飓风武装直升机', role: 'air', role_name: 'T1 速射机炮炮艇',
    cnc4_scale: 0.64, cost: 950, build_time: 11, hp: 600, armor: 'light', ra2_armor: 'light',
    cnc4_armor: 'medium_air', speed: 142, radius: 18, sight: 600, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly', detect_stealth: true,
    move: { speed: 142, rot: 180, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftCGattlingMachineGun', damage: 14, range: 280, cooldown: 0.16,
      attack_type: 'bullet', projectile_speed: 1250, ra2_aa: true, ra2_ag: true, ra2_warhead: 'SA',
      report: v('C4GDI_HURRICANE').fire || '', cnc4_fx: 'mg_gun',
      cnc4_category: 'GUN', can_fire_while_moving: true,
      cnc4_clip: { size: 24, reload_mode: 'auto', clip_reload_time: 3.0, firing_duration: 0.14, draw_bar: true },
    },
    desc: 'C&C4 GDI 支援系 T1 速射机炮直升机：反步兵与轻甲空中杀手，具备反隐与紧急装填技能。',
  },
  {
    id: 'C4GDI_SPANNER', ea_id: 'GDIAircraftO', econ_role: 'air',
    name: '扳手维修机', role: 'air', role_name: 'T1 战地空军维修机',
    cnc4_scale: 0.85, cost: 650, build_time: 9, hp: 320, armor: 'light', ra2_armor: 'light',
    cnc4_armor: 'light', speed: 158, radius: 14, sight: 560, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly', cnc4_healer: true,
    move: { speed: 158, rot: 220, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftOHealWeapon', damage: 30, range: 240, cooldown: 0.8,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_SPANNER').fire || '', cnc4_fx: 'repair_beam',
      cnc4_category: 'LASER', cnc4_heal_weapon: true, can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T1 高速维修飞行器：远程维修光束可同时修复空地友军，按 Q 释放净化脉冲清除友军减益并削弱敌军射速。',
  },
  {
    id: 'C4GDI_PALADIN', ea_id: 'GDIAircraftP', econ_role: 'air',
    name: '圣骑士拦截机', role: 'air', role_name: 'T1 反导激光战机',
    cnc4_scale: 0.60, cost: 1050, build_time: 12, hp: 650, armor: 'light', ra2_armor: 'light',
    cnc4_armor: 'medium_air', cnc4_point_defense: true, speed: 148, radius: 19, sight: 620, tech_level: 1,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly',
    move: { speed: 148, rot: 195, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftPAntiRocketLaser1', damage: 58, range: 350, cooldown: 1.35,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_PALADIN').fire || '', cnc4_fx: 'striker_laser',
      cnc4_category: 'LASER', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T1 点防御激光战机：自动拦截附近敌方导弹与炮弹，并配备高精准对地/对空脉冲激光。',
  },
  {
    id: 'C4GDI_HAMMERHEAD', ea_id: 'GDIAircraftQ', econ_role: 'air',
    name: '锤头鲨炮艇', role: 'air', role_name: 'T2 重型机炮火箭炮艇',
    cnc4_scale: 0.46, cost: 1350, build_time: 13, hp: 1000, armor: 'heavy', ra2_armor: 'light',
    cnc4_armor: 'medium_air', speed: 136, radius: 22, sight: 620, tech_level: 2,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly',
    move: { speed: 136, rot: 165, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftQGatlingGunWeapon', damage: 26, range: 310, cooldown: 0.22,
      attack_type: 'bullet', projectile_speed: 1250, ra2_aa: true, ra2_ag: true, ra2_warhead: 'SA',
      report: v('C4GDI_HAMMERHEAD').fire || '', cnc4_fx: 'mg_gun',
      cnc4_category: 'GUN', can_fire_while_moving: true,
      cnc4_clip: { size: 20, reload_mode: 'auto', clip_reload_time: 3.2, firing_duration: 0.18, draw_bar: true },
    },
    desc: 'C&C4 GDI 支援系 T2 重装甲武装炮艇：1000 HP，双联重机炮与火箭弹幕持续压制，按 Q 开启狂暴过载火力全开。',
  },
  {
    id: 'C4GDI_FIREHAWK', ea_id: 'GDIAircraftH', econ_role: 'air',
    name: '火鹰战机', role: 'air', role_name: 'T2 高速对地/防空战机',
    cnc4_scale: 0.56, cost: 1250, build_time: 12, hp: 560, armor: 'light', ra2_armor: 'light',
    cnc4_armor: 'medium_air', speed: 196, radius: 19, sight: 660, tech_level: 2,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly',
    move: { speed: 196, rot: 210, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftHBomb', damage: 220, aoe: 72, splash: 72, range: 290, cooldown: 0.45,
      attack_type: 'missile', projectile_speed: 880, ra2_aa: true, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_FIREHAWK').fire || '', cnc4_fx: 'orca_rocket',
      cnc4_category: 'BLAST', can_fire_while_moving: true,
      cnc4_clip: { size: 2, reload_mode: 'return_to_base', clip_reload_time: 5.5, firing_duration: 0.35, draw_bar: true },
    },
    desc: 'C&C4 GDI 支援系 T2 超音速轰炸拦截机：高速投掷重型对地炸弹与防空导弹，弹药耗尽后自动返航至爬行者补弹。',
  },
  {
    id: 'C4GDI_CONDUCTOR', ea_id: 'GDIVehicleAJ', econ_role: 'support',
    name: '导体电磁车', role: 'vehicle', role_name: 'T2 电磁静滞支援车',
    cnc4_scale: 0.66, cost: 1150, build_time: 12, hp: 620, armor: 'medium', ra2_armor: 'light',
    cnc4_armor: 'medium_ground', cnc4_directional_armor: true, cnc4_cliff_climb: true,
    speed: 92, radius: 18, sight: 560, tech_level: 2,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['vehicle'],
    move: { speed: 92, rot: 175, accel_time: 0.25, accelerates: true, turret: true, crusher: false, movement_zone: 'Normal' },
    weapon: {
      name: 'GDIVehicleAJGrenadeWeapon', damage: 55, aoe: 60, splash: 60, range: 280, cooldown: 2.1,
      attack_type: 'cannon', projectile_speed: 840, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_CONDUCTOR').fire || '', cnc4_fx: 'sonic_blast',
      cnc4_category: 'BLAST', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T2 电磁支援步行车：发射范围电磁手雷，按 Q 释放静滞力场或电磁脉冲瘫痪敌军。',
  },
  {
    id: 'C4GDI_THUNDERHEAD', ea_id: 'GDIVehicleAK', econ_role: 'heavy_air',
    name: '雷暴重型战机', role: 'air', role_name: 'T3 空地双态激光巨兽',
    cnc4_scale: 0.56, cost: 1750, build_time: 15, hp: 1180, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'heavy', speed: 126, radius: 24, sight: 700, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly',
    move: { speed: 126, rot: 140, turret: true, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIVehicleAKLaser', damage: 175, range: 470, cooldown: 2.25,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_THUNDERHEAD').fire || '', cnc4_fx: 'titan_laser',
      cnc4_category: 'LASER', can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T3 变形重型激光战机：470px 超远程重型激光，按 Q 切换对地重炮与高速制空形态。',
  },
  {
    id: 'C4GDI_ARCHANGEL', ea_id: 'GDIAircraftD', econ_role: 'support',
    name: '大天使重型维修舰', role: 'air', role_name: 'T3 三束空天医疗母舰',
    cnc4_scale: 0.48, cost: 1650, build_time: 15, hp: 960, armor: 'heavy', ra2_armor: 'light',
    cnc4_armor: 'medium_air', speed: 118, radius: 24, sight: 640, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly', cnc4_healer: true,
    move: { speed: 118, rot: 140, turret: false, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftDHealingWeapon1', damage: 55, range: 310, cooldown: 0.85,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_ARCHANGEL').fire || '', cnc4_fx: 'repair_beam',
      cnc4_category: 'LASER', cnc4_heal_weapon: true, can_fire_while_moving: true,
    },
    desc: 'C&C4 GDI 支援系 T3 旗舰维修母舰：同时投射多束高效维修光束，按 Q 启动群体紧急大修与友军增伤力场。',
  },
  {
    id: 'C4GDI_KODIAK', ea_id: 'GDIAircraftF', econ_role: 'heavy_air',
    name: '科迪亚克空中战列舰', role: 'air', role_name: 'T3 旗舰级空天战列舰',
    cnc4_scale: 0.46, cost: 2300, build_time: 18, hp: 1850, armor: 'heavy', ra2_armor: 'heavy',
    cnc4_armor: 'heavy', speed: 92, radius: 30, sight: 680, tech_level: 3,
    built_at: 'C4GDI_CRAWLER_SUP', ra2_prereq: ['C4GDI_CRAWLER_SUP'],
    tags: ['air'], movement_zone: 'fly',
    move: { speed: 92, rot: 95, turret: true, movement_zone: 'Fly' },
    weapon: {
      name: 'GDIAircraftFWeaponA', damage: 130, aoe: 68, splash: 68, range: 490, cooldown: 0.45,
      attack_type: 'cannon', projectile_speed: 900, ra2_aa: false, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_KODIAK').fire || '', cnc4_fx: 'artillery_cannon',
      cnc4_category: 'BLAST', can_fire_while_moving: true,
      cnc4_clip: { size: 3, reload_mode: 'auto', clip_reload_time: 3.4, firing_duration: 0.4, draw_bar: true },
    },
    desc: 'C&C4 GDI 支援系 T3 终极旗舰空中战列舰：三联装巨炮高空齐射轰炸地面，按 Q 启动重装甲强化大幅减伤。',
  },
];

const NEW_BUILDINGS = [
  {
    id: 'C4GDI_BUNKER', ea_id: 'GDIStructureB', econ_role: 'defense',
    name: 'GDI 防御碉堡', role: 'defense', cnc4_scale: 0.62,
    cost: 700, build_time: 10, hp: 900, armor: 'structure', ra2_armor: 'concrete',
    cnc4_armor: 'reinforced', foundation: '2x2', radius: 36, sight: 500, power: -25, adjacent: 4,
    tech_level: 1, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    garrison_capacity: 3,
    weapon: {
      name: 'GDIStructureBMachineGun', damage: 18, range: 330, cooldown: 0.22,
      attack_type: 'bullet', projectile_speed: 1200, ra2_aa: false, ra2_ag: true, ra2_warhead: 'SA',
      report: v('C4GDI_BUNKER').fire || '', cnc4_fx: 'mg_gun', cnc4_category: 'GUN',
    },
    desc: 'C&C4 GDI 防御系 T1 重机枪碉堡：高耐久反步兵与轻甲自动机枪塔，并支持驻守步兵增援火力。',
  },
  {
    id: 'C4GDI_TUNNEL', ea_id: 'GDIStructureE', econ_role: 'defense',
    name: '地下通道网络', role: 'defense', cnc4_scale: 0.54,
    cost: 900, build_time: 10, hp: 750, armor: 'structure', ra2_armor: 'steel',
    cnc4_armor: 'reinforced', foundation: '2x2', radius: 38, sight: 440, power: -20, adjacent: 5,
    tech_level: 1, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    cnc4_tunnel: true, repair_aura: { range: 200, hps: 12, target_air: false },
    desc: 'C&C4 GDI 防御系 T1 地下通道枢纽：建造两座以上时，驻防附近提供战地快速维修与前线调兵节点。',
  },
  {
    id: 'C4GDI_FALCON', ea_id: 'GDIStructureF', econ_role: 'advanced',
    name: '猎鹰多管火箭炮', role: 'defense', cnc4_scale: 0.66,
    cost: 1250, build_time: 14, hp: 780, armor: 'structure', ra2_armor: 'steel',
    cnc4_armor: 'reinforced', foundation: '2x2', radius: 36, sight: 600, power: -45, adjacent: 4,
    tech_level: 2, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    weapon: {
      name: 'GDIStructureFRocketPacks', damage: 64, aoe: 36, splash: 36, range: 475, cooldown: 0.22,
      attack_type: 'missile', projectile_speed: 820, ra2_aa: true, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_FALCON').fire || '', cnc4_fx: 'crawler_rocket', cnc4_category: 'ROCKET',
      cnc4_clip: { size: 4, reload_mode: 'auto', clip_reload_time: 4.2, firing_duration: 0.22, draw_bar: true },
    },
    desc: 'C&C4 GDI 防御系 T2 四联装远程多管火箭防御塔：475px 射程，同时覆盖防空与地面集群轰炸。',
  },
  {
    id: 'C4GDI_FOCUS', ea_id: 'GDIStructureG', econ_role: 'advanced',
    name: '聚焦光束塔', role: 'defense', cnc4_scale: 0.66,
    cost: 1300, build_time: 14, hp: 720, armor: 'structure', ra2_armor: 'steel',
    cnc4_armor: 'reinforced', foundation: '2x2', radius: 36, sight: 600, power: -50, adjacent: 4,
    tech_level: 2, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    weapon: {
      name: 'GDIStructureGLaserWeapon', damage: 135, range: 500, cooldown: 1.9,
      attack_type: 'laser', projectile_speed: 0, ra2_aa: false, ra2_ag: true, ra2_warhead: 'AP',
      report: v('C4GDI_FOCUS').fire || '', cnc4_fx: 'titan_laser', cnc4_category: 'LASER',
      cnc4_emp_chance: 0.35,
    },
    desc: 'C&C4 GDI 防御系 T2 远程重型聚焦激光塔：500px 超长射程高能激光专克重甲，命中附带电磁减速与破盾压制。',
  },
  {
    id: 'C4GDI_SKYSTRIKE', ea_id: 'GDIStructureH', econ_role: 'advanced',
    name: '天击火炮堡垒', role: 'defense', cnc4_scale: 0.56,
    cost: 1650, build_time: 18, hp: 1100, armor: 'structure', ra2_armor: 'concrete',
    cnc4_armor: 'reinforced', foundation: '3x3', radius: 46, sight: 820, power: -65, adjacent: 4,
    tech_level: 3, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    weapon: {
      name: 'GDIStructureHCannon', damage: 245, aoe: 95, splash: 95, range: 760, min_range: 150, cooldown: 3.6,
      attack_type: 'cannon', projectile_speed: 780, ra2_aa: false, ra2_ag: true, ra2_warhead: 'HE',
      report: v('C4GDI_SKYSTRIKE').fire || '', cnc4_fx: 'sonic_heavy', cnc4_category: 'BLAST',
    },
    desc: 'C&C4 GDI 防御系 T3 超远程重炮阵地：760px 纵深火力覆盖，远程压制敌方攻城纵队与爬行者基地。',
  },
  {
    id: 'C4GDI_CRYSTAL_SHIELD', ea_id: 'GDIStructureI', econ_role: 'advanced',
    name: '水晶护盾塔', role: 'defense', cnc4_scale: 0.56,
    cost: 1500, build_time: 16, hp: 1000, armor: 'structure', ra2_armor: 'steel',
    cnc4_armor: 'reinforced', foundation: '2x2', radius: 38, sight: 520, power: -55, adjacent: 4,
    tech_level: 3, tags: ['building', 'defense'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    cnc4_shield_max: 900, cnc4_shield_regen: 45, cnc4_crystal_shield_tower: true,
    repair_aura: { range: 320, hps: 24, target_air: true },
    desc: 'C&C4 GDI 防御系 T3 能量水晶护盾塔：为 320px 内友军建筑与部队持续投射高能护盾回复与减伤力场。',
  },
  {
    id: 'C4GDI_ION_CANNON', ea_id: 'GDIStructureJ', econ_role: 'super',
    name: '离子炮控制中心', role: 'defense', cnc4_scale: 0.54,
    cost: 3500, build_time: 26, hp: 1600, armor: 'structure', ra2_armor: 'concrete',
    cnc4_armor: 'reinforced', foundation: '3x3', radius: 48, sight: 560, power: -100, adjacent: 4,
    tech_level: 3, tags: ['building', 'defense', 'superweapon'], ra2_prereq: ['C4GDI_CRAWLER_DEF'],
    cnc4_ion_cannon: true,
    desc: 'C&C4 GDI 防御系 T3 终极轨道超级武器：充能完毕后可在全图任意位置召唤毁灭性轨道离子炮光柱打击。',
  },
];

// Upsert into cnc4_gdi.json
const existingUnitIdx = new Map(gdi.units.map((u, i) => [u.id, i]));
for (const raw of NEW_UNITS) {
  const { ea_id, econ_role, ...u } = raw;
  const full = {
    ra2: true,
    faction: 'gdi',
    production_seconds_native: true,
    cnc4_model: `res://assets/cnc4/gdi/${u.id}/`,
    cnc4_frame_size: safeFrameSize(u.id, u.cnc4_scale, false),
    voice: v(u.id),
    cross_radius: u.role === 'infantry' ? 9 : 16,
    ...u,
  };
  if (existingUnitIdx.has(u.id)) gdi.units[existingUnitIdx.get(u.id)] = full;
  else gdi.units.push(full);
  gdi.art[u.id] = {
    cameo: `res://assets/cnc4/gdi/${u.id}/button.png`,
    portrait: `res://assets/cnc4/gdi/${u.id}/portrait.png`,
  };
}

const existingBldIdx = new Map(gdi.buildings.map((b, i) => [b.id, i]));
for (const raw of NEW_BUILDINGS) {
  const { ea_id, econ_role, ...b } = raw;
  const full = {
    ra2: true,
    faction: 'gdi',
    production_seconds_native: true,
    cnc4_model: `res://assets/cnc4/gdi/${b.id}/`,
    cnc4_frame_size: safeFrameSize(b.id, b.cnc4_scale, true),
    voice: v(b.id),
    cnc4_directional_armor: false,
    cross_radius: b.foundation === '3x3' ? 28 : 22,
    ...b,
  };
  if (existingBldIdx.has(b.id)) gdi.buildings[existingBldIdx.get(b.id)] = full;
  else gdi.buildings.push(full);
  gdi.art[b.id] = {
    cameo: `res://assets/cnc4/gdi/${b.id}/button.png`,
    portrait: `res://assets/cnc4/gdi/${b.id}/portrait.png`,
  };
}

// Update crawler build lists (preserving existing entries!)
const appendUnique = (arr, items) => { for (const x of items) if (!arr.includes(x)) arr.push(x); };
const crawlerOff = gdi.buildings.find(b => b.id === 'C4GDI_CRAWLER');
const crawlerDef = gdi.buildings.find(b => b.id === 'C4GDI_CRAWLER_DEF');
const crawlerSup = gdi.buildings.find(b => b.id === 'C4GDI_CRAWLER_SUP');
if (crawlerOff) appendUnique(crawlerOff.builds, ['C4GDI_ENGINEER']);
if (crawlerDef) appendUnique(crawlerDef.builds, [
  'C4GDI_ENGINEER', 'C4GDI_DOZER', 'C4GDI_ENFORCER', 'C4GDI_DEFENDER', 'C4GDI_LANCER',
  'C4GDI_SPARTAN', 'C4GDI_RAIDER', 'C4GDI_ARMADILLO', 'C4GDI_CAPTAIN', 'C4GDI_RHINO', 'C4GDI_JUGGERNAUT',
]);
if (crawlerSup) appendUnique(crawlerSup.builds, [
  'C4GDI_ENGINEER', 'C4GDI_SHEPPARD', 'C4GDI_HURRICANE', 'C4GDI_SPANNER', 'C4GDI_PALADIN',
  'C4GDI_HAMMERHEAD', 'C4GDI_FIREHAWK', 'C4GDI_CONDUCTOR', 'C4GDI_THUNDERHEAD', 'C4GDI_ARCHANGEL', 'C4GDI_KODIAK',
]);

// Enhance existing Mastodon, Mammoth, and Cliff-Climbing units with non-numeric mechanism flags (preserve all stats!)
const cliffIds = new Set(['C4GDI_TROOPER', 'C4GDI_COMMANDO', 'C4GDI_STRIKER', 'C4GDI_TALON', 'C4GDI_SHOCKWAVE']);
for (const u of gdi.units) {
  if (cliffIds.has(u.id)) u.cnc4_cliff_climb = true;
  if (u.id === 'C4GDI_MASTODON') {
    u.cnc4_spawns_husk = true;
    u.cnc4_sweep_strafe = true;
    if (u.weapon) {
      u.weapon.can_fire_while_moving = true;
      u.weapon.cnc4_sweep_shots = 4;
      u.weapon.cnc4_sweep_spread = 46;
    }
    u.cnc4_secondary_weapon = {
      name: 'GDIVehicleLRocketWeapon',
      damage: 40,
      aoe: 14,
      range: 340,
      cooldown: 1.65,
      attack_type: 'missile',
      projectile_speed: 820,
      ra2_aa: true,
      ra2_ag: true,
      ra2_warhead: 'AP',
      report: 'CNC4_C4GDI_TALON_fire',
      cnc4_fx: 'crawler_rocket',
      cnc4_category: 'ROCKET',
    };
  }
  if (u.id === 'C4GDI_MAMMOTH') {
    u.cnc4_spawns_husk = true;
    u.cnc4_taunt_laser = {
      range: 280,
      duration: 2.5,
      interval: 2.0,
    };
  }
}

// Merge extracted audio entries & specs into cnc4_gdi.json sounds catalog (read by GameData._load_yr_pack)
gdi.sounds = gdi.sounds || { entries: {}, specs: {} };
gdi.sounds.entries = gdi.sounds.entries || {};
gdi.sounds.specs = gdi.sounds.specs || {};
for (const [k, v] of Object.entries(extDoc.audioCatalog.entries || {})) {
  if (!(k in gdi.sounds.entries)) gdi.sounds.entries[k] = v;
}
Object.assign(gdi.sounds.specs, extDoc.audioCatalog.specs || {});
delete gdi.audio;

fs.writeFileSync(GDI_JSON, JSON.stringify(gdi, null, 2) + '\n');

// Update cnc4_commander.json entitlements & units mapping
const eaToIron = new Map();
for (const u of [...NEW_UNITS, ...NEW_BUILDINGS]) eaToIron.set(u.ea_id, u.id);
let mappedEnts = 0;
for (const row of Object.values(cmd.entitlements)) {
  if (row.faction === 'GDI' && eaToIron.has(row.asset)) {
    row.unit = eaToIron.get(row.asset);
    mappedEnts++;
  }
}
for (const raw of [...NEW_UNITS, ...NEW_BUILDINGS]) {
  const xmlRel = extById.get(raw.id)?.xml;
  let cmds = [];
  if (xmlRel) {
    const txt = fs.readFileSync(path.join(XML_ROOT, 'GDI', xmlRel), 'utf8');
    const cs = (txt.match(/CommandSet="([^"]+)"/) || [])[1];
    if (cs && cmdSets.has(cs)) cmds = cmdSets.get(cs);
  }
  cmd.units[raw.id] = {
    ea_id: raw.ea_id,
    hp: raw.hp,
    build_time: raw.build_time,
    speed: raw.speed || 0,
    sight: raw.sight,
    commands: cmds,
    weapons: raw.weapon ? { primary: { name: raw.weapon.name, range: raw.weapon.range, damage: raw.weapon.damage } } : {},
  };
}
fs.writeFileSync(CMD_JSON, JSON.stringify(cmd, null, 2) + '\n');

// Update cross_economy.json roles (column index 5 is CNC4)
const allRegistered = new Set();
for (const row of Object.values(econ.roles)) {
  for (const id of row[5].split(' ').filter(Boolean)) allRegistered.add(id);
}
for (const raw of [...NEW_UNITS, ...NEW_BUILDINGS]) {
  if (allRegistered.has(raw.id)) continue;
  const roleRow = econ.roles[raw.econ_role];
  if (!roleRow) throw new Error('Unknown econ_role: ' + raw.econ_role);
  roleRow[5] = roleRow[5] ? `${roleRow[5]} ${raw.id}` : raw.id;
  allRegistered.add(raw.id);
}
fs.writeFileSync(ECON_JSON, JSON.stringify(econ, null, 2) + '\n');

console.log(`Merged ${NEW_UNITS.length} units + ${NEW_BUILDINGS.length} structures into cnc4_gdi.json (total units=${gdi.units.length}, buildings=${gdi.buildings.length})`);
console.log(`Mapped ${mappedEnts} commander entitlements in cnc4_commander.json`);
