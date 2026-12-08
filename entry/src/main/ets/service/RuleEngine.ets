import { DeviceState, EngineResult, EnvSnapshot, LogEntry, LogStatus, Rule } from '../model/Models';
import { RuleValidator } from '../model/RuleValidator';

/**
 * 规则引擎：给定一次环境快照，按优先级顺序求值规则并生成设备变化与执行日志。
 * 只做纯计算，不读写页面状态、不碰持久化，因此可以脱离 UI 直接单元测试。
 */
export class RuleEngine {
  /**
   * @param env     本次模拟的环境快照
   * @param rules   用户配置的规则集合（含停用规则）
   * @param devices 当前设备状态，内部会复制一份，不修改入参
   * @returns 设备最终状态、按执行顺序排列的日志、触发数与应用数
   */
  static evaluate(env: EnvSnapshot, rules: Rule[], devices: DeviceState[]): EngineResult {
    let envError: string = RuleValidator.checkEnv(env);
    if (envError !== '') {
      throw new Error(envError);
    }
    let deviceError: string = RuleValidator.checkDevices(devices);
    if (deviceError !== '') {
      throw new Error(deviceError);
    }

    // 深拷贝，保证界面拿到的旧状态不被污染，也方便撤销「本次演练」
    let working: DeviceState[] = [];
    let deviceIds: string[] = [];
    for (let i = 0; i < devices.length; i++) {
      working.push(devices[i].copy());
      deviceIds.push(devices[i].id);
    }

    let ordered: Rule[] = RuleEngine.sortByPriority(rules);
    let logs: LogEntry[] = [];
    let triggered: number = 0;
    let applied: number = 0;
    // 本轮已被哪条规则写入，用于冲突判定（同设备只允许一条规则生效）
    let ownerDevice: string[] = [];
    let ownerRule: string[] = [];

    for (let i = 0; i < ordered.length; i++) {
      let rule: Rule = ordered[i];

      if (!rule.enabled) {
        logs.push(new LogEntry(logs.length + 1, rule.id, rule.name, LogStatus.DISABLED,
          '规则已停用，跳过求值', rule.targetId, '', ''));
        continue;
      }

      let ruleError: string = RuleValidator.checkRule(rule, deviceIds);
      if (ruleError !== '') {
        logs.push(new LogEntry(logs.length + 1, rule.id, rule.name, LogStatus.INVALID,
          ruleError, rule.targetId, '', ''));
        continue;
      }

      if (!RuleEngine.matches(env, rule)) {
        continue;
      }
      triggered++;

      let index: number = deviceIds.indexOf(rule.targetId);
      let device: DeviceState = working[index];
      let before: string = device.describe();

      let owner: string = RuleEngine.findOwner(ownerDevice, ownerRule, rule.targetId);
      if (owner !== '') {
        logs.push(new LogEntry(logs.length + 1, rule.id, rule.name, LogStatus.CONFLICT,
          `冲突：${device.label}已由规则 ${owner} 控制，本条按优先级让位`, rule.targetId, before, before));
        continue;
      }

      if (device.sameAs(rule.targetPower, rule.targetLevel)) {
        logs.push(new LogEntry(logs.length + 1, rule.id, rule.name, LogStatus.UNCHANGED,
          '设备已处于目标状态，不重复下发', rule.targetId, before, before));
        continue;
      }

      device.power = rule.targetPower;
      device.level = rule.targetLevel;
      ownerDevice.push(rule.targetId);
      ownerRule.push(rule.id);
      applied++;
      logs.push(new LogEntry(logs.length + 1, rule.id, rule.name, LogStatus.APPLIED,
        `命中「${rule.conditionText()}」`, rule.targetId, before, device.describe()));
    }

    return new EngineResult(working, logs, triggered, applied);
  }

  /** 条件之间是「且」：任一条件不满足即整条规则不命中 */
  static matches(env: EnvSnapshot, rule: Rule): boolean {
    for (let i = 0; i < rule.conditions.length; i++) {
      if (!rule.conditions[i].matches(env)) {
        return false;
      }
    }
    return true;
  }

  /** 优先级数值大的先执行，同优先级按规则 id 升序，保证结果可复现 */
  static sortByPriority(rules: Rule[]): Rule[] {
    let list: Rule[] = [];
    for (let i = 0; i < rules.length; i++) {
      list.push(rules[i]);
    }
    list.sort((a: Rule, b: Rule): number => {
      if (a.priority !== b.priority) {
        return b.priority - a.priority;
      }
      if (a.id === b.id) {
        return 0;
      }
      return a.id < b.id ? -1 : 1;
    });
    return list;
  }

  static findOwner(ownerDevice: string[], ownerRule: string[], deviceId: string): string {
    let index: number = ownerDevice.indexOf(deviceId);
    if (index < 0) {
      return '';
    }
    return ownerRule[index];
  }
}
