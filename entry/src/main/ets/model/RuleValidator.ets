import { Condition, DeviceState, EnvSnapshot, Metrics, Ops, Rule } from './Models';

/**
 * 规则与环境数据的合法性校验。
 * 校验函数返回空字符串表示合法，返回非空字符串即为给用户看的错误原因。
 * 把校验与求值分开，异常场景才能在单元测试里单独构造。
 */
export class RuleValidator {
  /** 环境快照必须落在各指标的物理量程内，否则求值没有意义 */
  static checkEnv(env: EnvSnapshot): string {
    return RuleValidator.checkValue(Metrics.TEMP, env.temp)
      + RuleValidator.checkValue(Metrics.HUMIDITY, env.humidity)
      + RuleValidator.checkValue(Metrics.LUX, env.lux);
  }

  static checkValue(metric: string, value: number): string {
    if (!Number.isFinite(value)) {
      return `环境数据非法：${Metrics.label(metric)}不是有效数值`;
    }
    if (value < Metrics.minValue(metric) || value > Metrics.maxValue(metric)) {
      return `环境数据越界：${Metrics.label(metric)}${value}${Metrics.unit(metric)}`
        + ` 不在 ${Metrics.minValue(metric)}~${Metrics.maxValue(metric)}${Metrics.unit(metric)} 之间`;
    }
    return '';
  }

  /** 规则参数校验：条件数量、指标名、比较符、阈值量程、目标设备与档位 */
  static checkRule(rule: Rule, deviceIds: string[]): string {
    if (rule.id === '') {
      return '规则编号不能为空';
    }
    if (rule.conditions.length === 0) {
      return '规则至少需要 1 个条件';
    }
    if (rule.conditions.length > 2) {
      return '规则最多支持 2 个条件';
    }
    for (let i = 0; i < rule.conditions.length; i++) {
      let error: string = RuleValidator.checkCondition(rule.conditions[i], i);
      if (error !== '') {
        return error;
      }
    }
    if (deviceIds.indexOf(rule.targetId) < 0) {
      return `目标设备 ${rule.targetId} 不存在`;
    }
    if (!Number.isFinite(rule.targetLevel)) {
      return '目标档位不是有效数值';
    }
    if (rule.targetLevel < 0 || rule.targetLevel > 100) {
      return `目标档位 ${rule.targetLevel} 超出 0~100`;
    }
    if (!Number.isFinite(rule.priority)) {
      return '优先级不是有效数值';
    }
    return '';
  }

  static checkCondition(cond: Condition, index: number): string {
    let no: string = `条件${index + 1}：`;
    if (!Metrics.isValid(cond.metric)) {
      return `${no}未知的环境指标 ${cond.metric}`;
    }
    if (!Ops.isValid(cond.op)) {
      return `${no}不支持的比较符 ${cond.op}`;
    }
    if (!Number.isFinite(cond.value)) {
      return `${no}阈值不是有效数值`;
    }
    if (cond.value < Metrics.minValue(cond.metric) || cond.value > Metrics.maxValue(cond.metric)) {
      return `${no}${Metrics.label(cond.metric)}阈值 ${cond.value}`
        + ` 超出 ${Metrics.minValue(cond.metric)}~${Metrics.maxValue(cond.metric)}`;
    }
    return '';
  }

  /** 批量校验，返回每条规则的错误信息，合法规则对应空字符串 */
  static checkRules(rules: Rule[], deviceIds: string[]): string[] {
    let errors: string[] = [];
    for (let i = 0; i < rules.length; i++) {
      errors.push(RuleValidator.checkRule(rules[i], deviceIds));
    }
    return errors;
  }

  /** 设备清单本身也要校验，重复 id 会让规则指向不明确 */
  static checkDevices(devices: DeviceState[]): string {
    let seen: string[] = [];
    for (let i = 0; i < devices.length; i++) {
      let id: string = devices[i].id;
      if (id === '') {
        return '设备编号不能为空';
      }
      if (seen.indexOf(id) >= 0) {
        return `设备编号重复：${id}`;
      }
      seen.push(id);
      if (devices[i].level < 0 || devices[i].level > 100) {
        return `设备 ${id} 的档位 ${devices[i].level} 超出 0~100`;
      }
    }
    return '';
  }
}
