import { Condition, DeviceState, LogEntry, Rule } from '../model/Models';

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

class LogJson {
  seq: number = 0;
  ruleId: string = '';
  ruleName: string = '';
  status: string = '';
  reason: string = '';
  deviceId: string = '';
  before: string = '';
  after: string = '';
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

  /** 执行日志也需要落盘，重启后能对上"上次演练"的过程 */
  static encodeLogs(logs: LogEntry[]): string {
    let list: LogJson[] = [];
    for (let i = 0; i < logs.length; i++) {
      let item: LogJson = new LogJson();
      item.seq = logs[i].seq;
      item.ruleId = logs[i].ruleId;
      item.ruleName = logs[i].ruleName;
      item.status = logs[i].status;
      item.reason = logs[i].reason;
      item.deviceId = logs[i].deviceId;
      item.before = logs[i].before;
      item.after = logs[i].after;
      list.push(item);
    }
    return JSON.stringify(list);
  }

  static decodeLogs(json: string): LogEntry[] {
    let raw: LogJson[] = [];
    try {
      raw = JSON.parse(json) as LogJson[];
    } catch (err) {
      throw new Error(`日志存档不是合法 JSON：${(err as Error).message}`);
    }
    if (!Array.isArray(raw)) {
      throw new Error('日志存档格式错误：期望数组');
    }
    let logs: LogEntry[] = [];
    for (let i = 0; i < raw.length; i++) {
      let item: LogJson = raw[i];
      logs.push(new LogEntry(item.seq, item.ruleId, item.ruleName, item.status, item.reason,
        item.deviceId, item.before, item.after));
    }
    return logs;
  }
}
