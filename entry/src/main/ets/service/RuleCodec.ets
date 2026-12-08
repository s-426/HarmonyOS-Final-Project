import { Condition, DeviceState, Rule } from '../model/Models';

/**
 * 存档编解码：把规则与设备序列化成字符串交给 Preferences 保存，重启后再还原成对象。
 * 单独成类的原因：JSON 里的对象没有方法，必须重新 new 出 Condition / Rule，
 * 否则恢复后的规则调用 matches() 会直接报错。
 */

class ConditionJson {
  metric: string = '';
  op: string = '';
  value: number = 0;
}

class RuleJson {
  id: string = '';
  name: string = '';
  enabled: boolean = true;
  priority: number = 0;
  targetId: string = '';
  targetPower: boolean = false;
  targetLevel: number = 0;
  conditions: ConditionJson[] = [];
}

class DeviceJson {
  id: string = '';
  label: string = '';
  power: boolean = false;
  level: number = 0;
}

export class RuleCodec {
  static encodeRules(rules: Rule[]): string {
    let list: RuleJson[] = [];
    for (let i = 0; i < rules.length; i++) {
      let rule: Rule = rules[i];
      let item: RuleJson = new RuleJson();
      item.id = rule.id;
      item.name = rule.name;
      item.enabled = rule.enabled;
      item.priority = rule.priority;
      item.targetId = rule.targetId;
      item.targetPower = rule.targetPower;
      item.targetLevel = rule.targetLevel;
      let conds: ConditionJson[] = [];
      for (let j = 0; j < rule.conditions.length; j++) {
        let cond: ConditionJson = new ConditionJson();
        cond.metric = rule.conditions[j].metric;
        cond.op = rule.conditions[j].op;
        cond.value = rule.conditions[j].value;
        conds.push(cond);
      }
      item.conditions = conds;
      list.push(item);
    }
    return JSON.stringify(list);
  }

  static decodeRules(json: string): Rule[] {
    let raw: RuleJson[] = [];
    try {
      raw = JSON.parse(json) as RuleJson[];
    } catch (err) {
      throw new Error(`规则存档不是合法 JSON：${(err as Error).message}`);
    }
    if (!Array.isArray(raw)) {
      throw new Error('规则存档格式错误：期望数组');
    }
    let rules: Rule[] = [];
    for (let i = 0; i < raw.length; i++) {
      let item: RuleJson = raw[i];
      let conds: Condition[] = [];
      for (let j = 0; j < item.conditions.length; j++) {
        conds.push(new Condition(item.conditions[j].metric, item.conditions[j].op, item.conditions[j].value));
      }
      let rule: Rule = new Rule(item.id, item.name, item.priority, conds,
        item.targetId, item.targetPower, item.targetLevel);
      rule.enabled = item.enabled;
      rules.push(rule);
    }
    return rules;
  }

  static encodeDevices(devices: DeviceState[]): string {
    let list: DeviceJson[] = [];
    for (let i = 0; i < devices.length; i++) {
      let item: DeviceJson = new DeviceJson();
      item.id = devices[i].id;
      item.label = devices[i].label;
      item.power = devices[i].power;
      item.level = devices[i].level;
      list.push(item);
    }
    return JSON.stringify(list);
  }

  static decodeDevices(json: string): DeviceState[] {
    let raw: DeviceJson[] = [];
    try {
      raw = JSON.parse(json) as DeviceJson[];
    } catch (err) {
      throw new Error(`设备存档不是合法 JSON：${(err as Error).message}`);
    }
    if (!Array.isArray(raw)) {
      throw new Error('设备存档格式错误：期望数组');
    }
    let devices: DeviceState[] = [];
    for (let i = 0; i < raw.length; i++) {
      devices.push(new DeviceState(raw[i].id, raw[i].label, raw[i].power, raw[i].level));
    }
    return devices;
  }
}
