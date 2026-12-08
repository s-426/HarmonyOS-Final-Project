import { describe, expect, it } from '@ohos/hypium';
import { Condition, DeviceState, EnvSnapshot, LogStatus, Metrics, Ops, Rule } from '../../../main/ets/model/Models';
import { RuleEngine } from '../../../main/ets/service/RuleEngine';

/** 四类可控设备，初始状态固定，保证每条用例可复现 */
function makeDevices(): DeviceState[] {
  let list: DeviceState[] = [];
  list.push(new DeviceState('light', '书房灯', false, 0));
  list.push(new DeviceState('ac', '空调', false, 26));
  list.push(new DeviceState('humidifier', '加湿器', false, 0));
  list.push(new DeviceState('curtain', '窗帘', true, 100));
  return list;
}

function ruleLightOn(): Rule {
  return new Rule('light-low-lux', '光线不足开灯', 3,
    [new Condition(Metrics.LUX, Ops.LTE, 300)], 'light', true, 80);
}

function ruleAcBasic(): Rule {
  return new Rule('ac-basic', '高温开空调', 5,
    [new Condition(Metrics.TEMP, Ops.GTE, 28)], 'ac', true, 60);
}

function ruleAcBoost(): Rule {
  return new Rule('ac-boost', '酷热强冷', 9,
    [new Condition(Metrics.TEMP, Ops.GTE, 30)], 'ac', true, 40);
}

/** 双条件规则，两个条件同时满足才触发 */
function ruleHumidify(): Rule {
  return new Rule('humidify', '高温干燥加湿', 6,
    [new Condition(Metrics.TEMP, Ops.GTE, 28), new Condition(Metrics.HUMIDITY, Ops.LTE, 40)],
    'humidifier', true, 50);
}

function ruleAcOff(): Rule {
  return new Rule('ac-off', '凉爽关空调', 4,
    [new Condition(Metrics.TEMP, Ops.LTE, 24)], 'ac', false, 0);
}

function demoRules(): Rule[] {
  return [ruleLightOn(), ruleAcBasic(), ruleAcBoost(), ruleHumidify(), ruleAcOff()];
}

export default function ruleEngineTest() {
  describe('RuleEngineTest', () => {
    // ---------- 正常 ----------
    it('正常：单条件命中后设备按规则调整', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(29, 55, 600);
      let devices: DeviceState[] = makeDevices();
      let result = RuleEngine.evaluate(env, [ruleAcBasic()], devices);

      expect(result.triggered).assertEqual(1);
      expect(result.applied).assertEqual(1);
      expect(result.logs.length).assertEqual(1);
      expect(result.logs[0].status).assertEqual(LogStatus.APPLIED);
      expect(result.devices[1].power).assertTrue();
      expect(result.devices[1].level).assertEqual(60);
      // 入参没有被就地修改
      expect(devices[1].power).assertFalse();
    });

    it('正常：双条件规则两条都满足才命中', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(29, 30, 600);
      let result = RuleEngine.evaluate(env, [ruleHumidify(), ruleAcBasic()], makeDevices());

      expect(result.applied).assertEqual(2);
      expect(result.logs[0].ruleId).assertEqual('humidify');
      expect(result.logs[1].ruleId).assertEqual('ac-basic');
      expect(result.devices[2].power).assertTrue();
      expect(result.devices[2].level).assertEqual(50);
    });

    it('正常：优先级高的规则先执行，同设备低优先级让位', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(31, 55, 600);
      let result = RuleEngine.evaluate(env, [ruleAcBasic(), ruleAcBoost()], makeDevices());

      expect(result.applied).assertEqual(1);
      expect(result.logs.length).assertEqual(2);
      expect(result.logs[0].ruleId).assertEqual('ac-boost');
      expect(result.logs[1].ruleId).assertEqual('ac-basic');
      expect(result.logs[1].status).assertEqual(LogStatus.CONFLICT);
      expect(result.devices[1].level).assertEqual(40);
    });

    it('正常：设备已是目标状态时不重复下发', 0, () => {
      let devices: DeviceState[] = makeDevices();
      devices[1].power = true;
      devices[1].level = 60;
      let env: EnvSnapshot = new EnvSnapshot(29, 55, 600);
      let result = RuleEngine.evaluate(env, [ruleAcBasic()], devices);

      expect(result.triggered).assertEqual(1);
      expect(result.applied).assertEqual(0);
      expect(result.logs[0].status).assertEqual(LogStatus.UNCHANGED);
      expect(result.devices[1].level).assertEqual(60);
    });

    // ---------- 边界 ----------
    it('边界：阈值取等号时判定为命中', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(28, 55, 600);
      let result = RuleEngine.evaluate(env, [ruleAcBasic()], makeDevices());

      expect(result.triggered).assertEqual(1);
      expect(result.devices[1].power).assertTrue();
    });

    it('边界：比阈值低 0.1 时不命中，空规则集返回空日志', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(27.9, 55, 600);
      let result = RuleEngine.evaluate(env, [ruleAcBasic()], makeDevices());
      expect(result.triggered).assertEqual(0);
      expect(result.logs.length).assertEqual(0);
      expect(result.devices[1].power).assertFalse();

      let empty = RuleEngine.evaluate(env, [], makeDevices());
      expect(empty.logs.length).assertEqual(0);
      expect(empty.devices.length).assertEqual(4);
    });

    it('边界：停用的规则保留在列表中但不执行', 0, () => {
      let rule: Rule = ruleAcBasic();
      rule.enabled = false;
      let env: EnvSnapshot = new EnvSnapshot(29, 55, 600);
      let result = RuleEngine.evaluate(env, [rule], makeDevices());

      expect(result.triggered).assertEqual(0);
      expect(result.logs.length).assertEqual(1);
      expect(result.logs[0].status).assertEqual(LogStatus.DISABLED);
      expect(result.devices[1].power).assertFalse();
    });

    it('边界：场景B（凉爽晴天）只关空调且不误触发加湿', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(22, 60, 500);
      let result = RuleEngine.evaluate(env, demoRules(), makeDevices());

      expect(result.logs.length).assertEqual(1);
      expect(result.logs[0].ruleId).assertEqual('ac-off');
      expect(result.devices[1].power).assertFalse();
      expect(result.devices[1].level).assertEqual(0);
      expect(result.devices[2].power).assertFalse();
      expect(result.devices[0].power).assertFalse();
    });

    // ---------- 异常 ----------
    it('异常：湿度 120% 越界时求值抛出可读错误', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(29, 120, 600);
      let caught: string = '';
      try {
        RuleEngine.evaluate(env, [ruleAcBasic()], makeDevices());
      } catch (err) {
        caught = (err as Error).message;
      }
      expect(caught.indexOf('湿度') >= 0).assertTrue();
      expect(caught.indexOf('120') >= 0).assertTrue();

      let nanEnv: EnvSnapshot = new EnvSnapshot(Number.NaN, 55, 600);
      let nanCaught: string = '';
      try {
        RuleEngine.evaluate(nanEnv, [ruleAcBasic()], makeDevices());
      } catch (err) {
        nanCaught = (err as Error).message;
      }
      expect(nanCaught.indexOf('温度') >= 0).assertTrue();
    });

    it('异常：阈值超出量程的规则被标记 invalid，其余规则照常执行', 0, () => {
      let bad: Rule = new Rule('humidify-bad', '湿度阈值误填 200', 6,
        [new Condition(Metrics.HUMIDITY, Ops.GTE, 200)], 'humidifier', true, 50);
      let env: EnvSnapshot = new EnvSnapshot(29, 55, 200);
      let result = RuleEngine.evaluate(env, [bad, ruleLightOn()], makeDevices());

      expect(result.logs.length).assertEqual(2);
      expect(result.logs[0].status).assertEqual(LogStatus.INVALID);
      expect(result.logs[0].reason.indexOf('超出') >= 0).assertTrue();
      expect(result.logs[1].ruleId).assertEqual('light-low-lux');
      expect(result.logs[1].status).assertEqual(LogStatus.APPLIED);
      expect(result.devices[2].power).assertFalse();
      expect(result.devices[0].power).assertTrue();
    });

    it('异常：目标设备不存在时该规则不生效并记录原因', 0, () => {
      let wrong: Rule = new Rule('wrong-device', '指向不存在的设备', 5,
        [new Condition(Metrics.TEMP, Ops.GTE, 28)], 'heater', true, 50);
      let env: EnvSnapshot = new EnvSnapshot(29, 55, 600);
      let result = RuleEngine.evaluate(env, [wrong], makeDevices());

      expect(result.applied).assertEqual(0);
      expect(result.logs.length).assertEqual(1);
      expect(result.logs[0].status).assertEqual(LogStatus.INVALID);
      expect(result.logs[0].reason.indexOf('heater') >= 0).assertTrue();
    });

    // ---------- 全流程 ----------
    it('正常：场景A 四条规则联动，执行顺序与最终状态符合预期', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(31, 35, 200);
      let result = RuleEngine.evaluate(env, demoRules(), makeDevices());

      expect(result.triggered).assertEqual(4);
      expect(result.applied).assertEqual(3);
      expect(result.logs.length).assertEqual(4);
      expect(result.logs[0].ruleId).assertEqual('ac-boost');
      expect(result.logs[1].ruleId).assertEqual('humidify');
      expect(result.logs[2].ruleId).assertEqual('ac-basic');
      expect(result.logs[3].ruleId).assertEqual('light-low-lux');
      expect(result.logs[2].status).assertEqual(LogStatus.CONFLICT);
      expect(result.devices[1].power).assertTrue();
      expect(result.devices[1].level).assertEqual(40);
      expect(result.devices[2].level).assertEqual(50);
      expect(result.devices[0].level).assertEqual(80);
      expect(result.devices[3].level).assertEqual(100);
    });
  });
}
