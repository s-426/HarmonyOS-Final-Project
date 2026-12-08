import { describe, expect, it } from '@ohos/hypium';
import { Condition, DeviceState, EnvSnapshot, Metrics, Ops, Rule } from '../../../main/ets/model/Models';
import { RuleValidator } from '../../../main/ets/model/RuleValidator';

function makeDevices(): DeviceState[] {
  let list: DeviceState[] = [];
  list.push(new DeviceState('light', '书房灯', false, 0));
  list.push(new DeviceState('ac', '空调', false, 26));
  list.push(new DeviceState('humidifier', '加湿器', false, 0));
  return list;
}

export default function ruleValidatorTest() {
  describe('RuleValidatorTest', () => {
    it('正常：合法环境与合法规则校验通过', 0, () => {
      let env: EnvSnapshot = new EnvSnapshot(26, 50, 800);
      expect(RuleValidator.checkEnv(env)).assertEqual('');

      let rule: Rule = new Rule('ac-basic', '高温开空调', 5,
        [new Condition(Metrics.TEMP, Ops.GTE, 28)], 'ac', true, 60);
      expect(RuleValidator.checkRule(rule, ['light', 'ac', 'humidifier'])).assertEqual('');
    });

    it('边界：量程端点合法，越界 1 个单位即报错', 0, () => {
      let edge: EnvSnapshot = new EnvSnapshot(50, 100, 2000);
      expect(RuleValidator.checkEnv(edge)).assertEqual('');

      let low: EnvSnapshot = new EnvSnapshot(-10, 0, 0);
      expect(RuleValidator.checkEnv(low)).assertEqual('');

      let over: EnvSnapshot = new EnvSnapshot(51, 50, 800);
      expect(RuleValidator.checkEnv(over).indexOf('温度') >= 0).assertTrue();
    });

    it('异常：设备编号重复与档位越界会被拦下', 0, () => {
      let dup: DeviceState[] = makeDevices();
      dup.push(new DeviceState('light', '重复的灯', false, 0));
      expect(RuleValidator.checkDevices(dup).indexOf('重复') >= 0).assertTrue();

      let badLevel: DeviceState[] = makeDevices();
      badLevel[0].level = 120;
      expect(RuleValidator.checkDevices(badLevel).indexOf('120') >= 0).assertTrue();
    });

    it('异常：规则条件缺失、比较符非法时给出具体原因', 0, () => {
      let noCond: Rule = new Rule('empty-cond', '没有条件', 5, [], 'ac', true, 60);
      expect(RuleValidator.checkRule(noCond, ['ac']).indexOf('至少') >= 0).assertTrue();

      let badOp: Rule = new Rule('bad-op', '比较符写错', 5,
        [new Condition(Metrics.TEMP, '>', 28)], 'ac', true, 60);
      expect(RuleValidator.checkRule(badOp, ['ac']).indexOf('比较符') >= 0).assertTrue();
    });

    it('正常：批量校验逐条返回结果，合法规则为空字符串', 0, () => {
      let good: Rule = new Rule('good', '正常规则', 5,
        [new Condition(Metrics.TEMP, Ops.GTE, 28)], 'ac', true, 60);
      let bad: Rule = new Rule('bad', '阈值越界', 5,
        [new Condition(Metrics.HUMIDITY, Ops.GTE, 200)], 'humidifier', true, 50);
      let errors: string[] = RuleValidator.checkRules([good, bad], ['ac', 'humidifier']);

      expect(errors.length).assertEqual(2);
      expect(errors[0]).assertEqual('');
      expect(errors[1].indexOf('200') >= 0).assertTrue();
    });
  });
}
