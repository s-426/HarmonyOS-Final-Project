import { describe, expect, it } from '@ohos/hypium';
import { Condition, DeviceState, EnvSnapshot, Metrics, Ops, Rule } from '../../../main/ets/model/Models';
import { RuleCodec } from '../../../main/ets/service/RuleCodec';
import { RuleEngine } from '../../../main/ets/service/RuleEngine';

function sampleRules(): Rule[] {
  let dual: Rule = new Rule('humidify', '高温干燥加湿', 6,
    [new Condition(Metrics.TEMP, Ops.GTE, 28), new Condition(Metrics.HUMIDITY, Ops.LTE, 40)],
    'humidifier', true, 50);
  let off: Rule = new Rule('ac-off', '凉爽关空调', 4,
    [new Condition(Metrics.TEMP, Ops.LTE, 24)], 'ac', false, 0);
  off.enabled = false;
  return [dual, off];
}

function sampleDevices(): DeviceState[] {
  let list: DeviceState[] = [];
  list.push(new DeviceState('light', '书房灯', false, 0));
  list.push(new DeviceState('ac', '空调', true, 40));
  list.push(new DeviceState('humidifier', '加湿器', false, 0));
  return list;
}

export default function ruleCodecTest() {
  describe('RuleCodecTest', () => {
    it('正常：规则存档往返后字段与条件保持一致', 0, () => {
      let rules: Rule[] = sampleRules();
      let json: string = RuleCodec.encodeRules(rules);
      let restored: Rule[] = RuleCodec.decodeRules(json);

      expect(restored.length).assertEqual(2);
      expect(restored[0].id).assertEqual('humidify');
      expect(restored[0].priority).assertEqual(6);
      expect(restored[0].conditions.length).assertEqual(2);
      expect(restored[0].conditions[1].op).assertEqual(Ops.LTE);
      expect(restored[0].conditions[1].value).assertEqual(40);
      expect(restored[1].enabled).assertFalse();
      expect(restored[1].targetPower).assertFalse();
    });

    it('正常：还原后的规则继续求值，结果与原始规则一致', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(29, 30, 500);
      let origin = RuleEngine.evaluate(env, sampleRules(), sampleDevices());
      let restoredRules: Rule[] = RuleCodec.decodeRules(RuleCodec.encodeRules(sampleRules()));
      let restored = RuleEngine.evaluate(env, restoredRules, sampleDevices());

      expect(restored.applied).assertEqual(origin.applied);
      expect(restored.logs.length).assertEqual(origin.logs.length);
      expect(restored.devices[2].power).assertTrue();
      expect(restored.devices[2].level).assertEqual(50);
    });

    it('正常：设备存档往返后状态一致', 0, () => {
      let restored: DeviceState[] = RuleCodec.decodeDevices(RuleCodec.encodeDevices(sampleDevices()));
      expect(restored.length).assertEqual(3);
      expect(restored[1].label).assertEqual('空调');
      expect(restored[1].power).assertTrue();
      expect(restored[1].level).assertEqual(40);
    });

    it('异常：非法 JSON 存档抛出带说明的错误', 0, () => {
      let caught: string = '';
      try {
        RuleCodec.decodeRules('[{id:"x",');
      } catch (err) {
        caught = (err as Error).message;
      }
      expect(caught.indexOf('JSON') >= 0).assertTrue();
    });

    it('异常：存档不是数组时拒绝恢复', 0, () => {
      let caught: string = '';
      try {
        RuleCodec.decodeRules('{"id":"x"}');
      } catch (err) {
        caught = (err as Error).message;
      }
      expect(caught.indexOf('数组') >= 0).assertTrue();
    });
  });
}
