/**
 * 业务数据模型：环境快照、设备状态、规则、执行日志
 * 说明：本文件只放数据结构与轻量的条件判定，不放页面代码，便于单元测试。
 */

/** 三项可调整的模拟环境数据 */
export class Metrics {
  static readonly TEMP: string = 'temp';
  static readonly HUMIDITY: string = 'humidity';
  static readonly LUX: string = 'lux';

  static label(metric: string): string {
    if (metric === Metrics.TEMP) {
      return '温度';
    }
    if (metric === Metrics.HUMIDITY) {
      return '湿度';
    }
    return '光照';
  }

  static unit(metric: string): string {
    if (metric === Metrics.TEMP) {
      return '℃';
    }
    if (metric === Metrics.HUMIDITY) {
      return '%';
    }
    return 'lx';
  }

  static minValue(metric: string): number {
    if (metric === Metrics.TEMP) {
      return -10;
    }
    return 0;
  }

  static maxValue(metric: string): number {
    if (metric === Metrics.TEMP) {
      return 50;
    }
    if (metric === Metrics.HUMIDITY) {
      return 100;
    }
    return 2000;
  }

  static isValid(metric: string): boolean {
    if (metric === Metrics.TEMP || metric === Metrics.HUMIDITY || metric === Metrics.LUX) {
      return true;
    }
    return false;
  }
}

/** 条件支持的比较符，闭区间语义 */
export class Ops {
  static readonly GTE: string = '>=';
  static readonly LTE: string = '<=';
  static readonly EQ: string = '==';

  static isValid(op: string): boolean {
    if (op === Ops.GTE || op === Ops.LTE || op === Ops.EQ) {
      return true;
    }
    return false;
  }

  /** 界面与日志里用的符号：≥ ≤ = */
  static symbol(op: string): string {
    if (op === Ops.GTE) {
      return ' ≥ ';
    }
    if (op === Ops.LTE) {
      return ' ≤ ';
    }
    return ' = ';
  }
}

/** 环境快照：一次模拟演练的输入 */
export class EnvSnapshot {
  temp: number;
  humidity: number;
  lux: number;

  constructor(temp: number, humidity: number, lux: number) {
    this.temp = temp;
    this.humidity = humidity;
    this.lux = lux;
  }

  valueOf(metric: string): number {
    if (metric === Metrics.TEMP) {
      return this.temp;
    }
    if (metric === Metrics.HUMIDITY) {
      return this.humidity;
    }
    return this.lux;
  }

  copy(): EnvSnapshot {
    return new EnvSnapshot(this.temp, this.humidity, this.lux);
  }

  describe(): string {
    return `${this.temp}℃ / ${this.humidity}% / ${this.lux}lx`;
  }
}

/** 可控制设备的状态：开关 + 档位（0~100） */
export class DeviceState {
  id: string;
  label: string;
  power: boolean;
  level: number;

  constructor(id: string, label: string, power: boolean, level: number) {
    this.id = id;
    this.label = label;
    this.power = power;
    this.level = level;
  }

  copy(): DeviceState {
    return new DeviceState(this.id, this.label, this.power, this.level);
  }

  describe(): string {
    let powerText: string = this.power ? '开' : '关';
    return `${this.label} ${powerText}/${this.level}档`;
  }

  sameAs(power: boolean, level: number): boolean {
    return this.power === power && this.level === level;
  }
}

/** 单条条件，例如「温度 >= 28」 */
export class Condition {
  metric: string;
  op: string;
  value: number;

  constructor(metric: string, op: string, value: number) {
    this.metric = metric;
    this.op = op;
    this.value = value;
  }

  matches(env: EnvSnapshot): boolean {
    let actual: number = env.valueOf(this.metric);
    if (this.op === Ops.GTE) {
      return actual >= this.value;
    }
    if (this.op === Ops.LTE) {
      return actual <= this.value;
    }
    return Math.abs(actual - this.value) < 0.0001;
  }

  describe(): string {
    return `${Metrics.label(this.metric)}${Ops.symbol(this.op)}${this.value}${Metrics.unit(this.metric)}`;
  }

  copy(): Condition {
    return new Condition(this.metric, this.op, this.value);
  }
}

/** 联动规则：1~2 条条件（多条之间为 AND），命中后设置某一台设备 */
export class Rule {
  id: string;
  name: string;
  enabled: boolean;
  priority: number;
  conditions: Condition[];
  targetId: string;
  targetPower: boolean;
  targetLevel: number;

  constructor(id: string, name: string, priority: number, conditions: Condition[],
              targetId: string, targetPower: boolean, targetLevel: number) {
    this.id = id;
    this.name = name;
    this.enabled = true;
    this.priority = priority;
    this.conditions = conditions;
    this.targetId = targetId;
    this.targetPower = targetPower;
    this.targetLevel = targetLevel;
  }

  conditionText(): string {
    let text: string = '';
    for (let i = 0; i < this.conditions.length; i++) {
      if (i > 0) {
        text += ' 且 ';
      }
      text += this.conditions[i].describe();
    }
    return text;
  }

  copy(): Rule {
    let conds: Condition[] = [];
    for (let i = 0; i < this.conditions.length; i++) {
      conds.push(this.conditions[i].copy());
    }
    let copyed: Rule = new Rule(this.id, this.name, this.priority, conds,
      this.targetId, this.targetPower, this.targetLevel);
    copyed.enabled = this.enabled;
    return copyed;
  }
}

/** 日志状态 */
export class LogStatus {
  static readonly APPLIED: string = 'applied';
  static readonly UNCHANGED: string = 'unchanged';
  static readonly CONFLICT: string = 'conflict';
  static readonly INVALID: string = 'invalid';
  static readonly DISABLED: string = 'disabled';
}

/** 一条执行记录，seq 即执行顺序 */
export class LogEntry {
  seq: number;
  ruleId: string;
  ruleName: string;
  status: string;
  reason: string;
  deviceId: string;
  before: string;
  after: string;

  constructor(seq: number, ruleId: string, ruleName: string, status: string, reason: string,
              deviceId: string, before: string, after: string) {
    this.seq = seq;
    this.ruleId = ruleId;
    this.ruleName = ruleName;
    this.status = status;
    this.reason = reason;
    this.deviceId = deviceId;
    this.before = before;
    this.after = after;
  }
}

/** 一次求值的完整结果，界面据此刷新设备卡片与日志列表 */
export class EngineResult {
  devices: DeviceState[];
  logs: LogEntry[];
  triggered: number;
  applied: number;

  constructor(devices: DeviceState[], logs: LogEntry[], triggered: number, applied: number) {
    this.devices = devices;
    this.logs = logs;
    this.triggered = triggered;
    this.applied = applied;
  }
}
