import { common } from '@kit.AbilityKit';
import { Condition, DeviceState, EnvSnapshot, LogEntry, LogStatus, Metrics, Ops, Rule } from '../model/Models';
import { RuleValidator } from '../model/RuleValidator';
import { RuleEngine } from '../service/RuleEngine';
import { RuleCodec } from '../service/RuleCodec';
import { RuleStore } from '../service/RuleStore';

const DEVICE_IDS: string[] = ['light', 'ac', 'humidifier', 'curtain'];
const DEVICE_LABELS: string[] = ['书房灯', '空调', '加湿器', '窗帘'];

/** 首次进入时的四台设备 */
function defaultDevices(): DeviceState[] {
  let list: DeviceState[] = [];
  list.push(new DeviceState('light', '书房灯', false, 0));
  list.push(new DeviceState('ac', '空调', false, 26));
  list.push(new DeviceState('humidifier', '加湿器', false, 0));
  list.push(new DeviceState('curtain', '窗帘', true, 100));
  return list;
}

/** 预置五条规则，其中 humidify 由两个条件共同决定 */
function defaultRules(): Rule[] {
  let rules: Rule[] = [];
  rules.push(new Rule('light-low-lux', '光线不足开灯', 3,
    [new Condition(Metrics.LUX, Ops.LTE, 300)], 'light', true, 80));
  rules.push(new Rule('ac-basic', '高温开空调', 5,
    [new Condition(Metrics.TEMP, Ops.GTE, 28)], 'ac', true, 60));
  rules.push(new Rule('ac-boost', '酷热强冷', 9,
    [new Condition(Metrics.TEMP, Ops.GTE, 30)], 'ac', true, 40));
  rules.push(new Rule('humidify', '高温干燥加湿', 6,
    [new Condition(Metrics.TEMP, Ops.GTE, 28), new Condition(Metrics.HUMIDITY, Ops.LTE, 40)],
    'humidifier', true, 50));
  rules.push(new Rule('ac-off', '凉爽关空调', 4,
    [new Condition(Metrics.TEMP, Ops.LTE, 24)], 'ac', false, 0));
  return rules;
}

function statusText(status: string): string {
  if (status === LogStatus.APPLIED) {
    return '生效';
  }
  if (status === LogStatus.CONFLICT) {
    return '冲突让位';
  }
  if (status === LogStatus.UNCHANGED) {
    return '无变化';
  }
  if (status === LogStatus.INVALID) {
    return '参数非法';
  }
  return '已停用';
}

function statusColor(status: string): string {
  if (status === LogStatus.APPLIED) {
    return '#1E9E62';
  }
  if (status === LogStatus.CONFLICT) {
    return '#D98E04';
  }
  if (status === LogStatus.INVALID) {
    return '#D93F3F';
  }
  return '#8A8F99';
}

function deviceIcon(deviceId: string): string {
  if (deviceId === 'light') {
    return '💡';
  }
  if (deviceId === 'ac') {
    return '❄';
  }
  if (deviceId === 'humidifier') {
    return '💧';
  }
  return '🪟';
}

function priorityColor(priority: number): string {
  if (priority >= 9) {
    return '#D93F3F';
  }
  if (priority >= 6) {
    return '#D98E04';
  }
  return '#2F6BFF';
}

function statusBg(status: string): string {
  if (status === LogStatus.APPLIED) {
    return '#E8F6EE';
  }
  if (status === LogStatus.CONFLICT) {
    return '#FDF1DC';
  }
  if (status === LogStatus.INVALID) {
    return '#FBE9E9';
  }
  return '#F1F2F4';
}

function metricOf(index: number): string {
  if (index === 1) {
    return Metrics.HUMIDITY;
  }
  if (index === 2) {
    return Metrics.LUX;
  }
  return Metrics.TEMP;
}

function metricIndexOf(metric: string): number {
  if (metric === Metrics.HUMIDITY) {
    return 1;
  }
  if (metric === Metrics.LUX) {
    return 2;
  }
  return 0;
}

function targetIndexOf(deviceId: string): number {
  let index: number = DEVICE_IDS.indexOf(deviceId);
  return index < 0 ? 0 : index;
}

@Entry
@Component
struct Index {
  // 首帧直接用默认数据，避免"先空后加载"闪一下；读到存档后整体替换
  @State rules: Rule[] = defaultRules();
  @State devices: DeviceState[] = defaultDevices();
  @State logs: LogEntry[] = [];
  @State envTemp: number = 26;
  @State envHumidity: number = 55;
  @State envLux: number = 500;
  @State message: string = '调整环境后点「执行演练」';

  // 规则编辑表单
  @State editing: boolean = false;
  @State editId: string = '';
  @State editName: string = '';
  @State editMetricIndex: number = 0;
  @State editOpIndex: number = 0;
  @State editValue: string = '28';
  @State useSecond: boolean = false;
  @State editMetric2Index: number = 0;
  @State editOp2Index: number = 1;
  @State editValue2: string = '40';
  @State editTargetIndex: number = 1;
  @State editPower: boolean = true;
  @State editLevel: string = '60';
  @State editPriority: string = '5';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    let context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      let rulesJson: string = await RuleStore.read(context, 'rules', '');
      let devicesJson: string = await RuleStore.read(context, 'devices', '');
      let logsJson: string = await RuleStore.read(context, 'logs', '');
      this.rules = rulesJson === '' ? defaultRules() : RuleCodec.decodeRules(rulesJson);
      this.devices = devicesJson === '' ? defaultDevices() : RuleCodec.decodeDevices(devicesJson);
      this.logs = logsJson === '' ? [] : RuleCodec.decodeLogs(logsJson);
      this.message = this.logs.length > 0 ? '已恢复上次的规则、设备状态与执行记录' : '调整环境后点「执行演练」';
    } catch (err) {
      this.rules = defaultRules();
      this.devices = defaultDevices();
      this.logs = [];
      this.message = `存档读取失败，已载入默认数据：${(err as Error).message}`;
    }
  }

  async persist(): Promise<void> {
    let context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    try {
      await RuleStore.write(context, 'rules', RuleCodec.encodeRules(this.rules));
      await RuleStore.write(context, 'devices', RuleCodec.encodeDevices(this.devices));
      await RuleStore.write(context, 'logs', RuleCodec.encodeLogs(this.logs));
    } catch (err) {
      this.message = `保存失败：${(err as Error).message}`;
    }
  }

  run(): void {
    try {
      let env: EnvSnapshot = new EnvSnapshot(this.envTemp, this.envHumidity, this.envLux);
      let result = RuleEngine.evaluate(env, this.rules, this.devices);
      this.devices = result.devices;
      this.logs = result.logs;
      this.message = `命中 ${result.triggered} 条，生效 ${result.applied} 条`;
    } catch (err) {
      this.message = `演练中止：${(err as Error).message}`;
    }
    this.persist();
  }

  toggleRule(ruleId: string, enabled: boolean): void {
    let next: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      let item: Rule = this.rules[i].copy();
      if (item.id === ruleId) {
        item.enabled = enabled;
      }
      next.push(item);
    }
    this.rules = next;
    this.persist();
  }

  deleteRule(ruleId: string): void {
    let next: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].id !== ruleId) {
        next.push(this.rules[i]);
      }
    }
    this.rules = next;
    this.message = '规则已删除';
    this.persist();
  }

  openNew(): void {
    this.editId = '';
    this.editName = '';
    this.editMetricIndex = 0;
    this.editOpIndex = 0;
    this.editValue = '28';
    this.useSecond = false;
    this.editMetric2Index = 0;
    this.editOp2Index = 1;
    this.editValue2 = '40';
    this.editTargetIndex = 1;
    this.editPower = true;
    this.editLevel = '60';
    this.editPriority = '5';
    this.message = '填写条件与动作后保存';
    this.editing = true;
  }

  openEdit(rule: Rule): void {
    this.editId = rule.id;
    this.editName = rule.name;
    this.editMetricIndex = metricIndexOf(rule.conditions[0].metric);
    this.editOpIndex = rule.conditions[0].op === Ops.GTE ? 0 : 1;
    this.editValue = `${rule.conditions[0].value}`;
    this.useSecond = rule.conditions.length > 1;
    if (rule.conditions.length > 1) {
      this.editMetric2Index = metricIndexOf(rule.conditions[1].metric);
      this.editOp2Index = rule.conditions[1].op === Ops.GTE ? 0 : 1;
      this.editValue2 = `${rule.conditions[1].value}`;
    }
    this.editTargetIndex = targetIndexOf(rule.targetId);
    this.editPower = rule.targetPower;
    this.editLevel = `${rule.targetLevel}`;
    this.editPriority = `${rule.priority}`;
    this.editing = true;
  }

  saveDraft(): void {
    if (this.editName.trim() === '') {
      this.message = '规则名称不能为空';
      return;
    }
    if (this.editValue.trim() === '') {
      this.message = '条件 1 的阈值不能为空';
      return;
    }
    if (this.editLevel.trim() === '' || this.editPriority.trim() === '') {
      this.message = '档位和优先级不能为空';
      return;
    }
    let metric: string = metricOf(this.editMetricIndex);
    let op: string = this.editOpIndex === 0 ? Ops.GTE : Ops.LTE;
    let conds: Condition[] = [new Condition(metric, op, Number.parseFloat(this.editValue))];
    if (this.useSecond) {
      if (this.editValue2.trim() === '') {
        this.message = '条件 2 的阈值不能为空';
        return;
      }
      conds.push(new Condition(metricOf(this.editMetric2Index),
        this.editOp2Index === 0 ? Ops.GTE : Ops.LTE, Number.parseFloat(this.editValue2)));
    }
    let rule: Rule = new Rule(this.editId === '' ? `rule-${Date.now()}` : this.editId,
      this.editName.trim(), Number.parseFloat(this.editPriority), conds,
      DEVICE_IDS[this.editTargetIndex], this.editPower, Number.parseFloat(this.editLevel));
    let error: string = RuleValidator.checkRule(rule, DEVICE_IDS);
    if (error !== '') {
      this.message = error;
      return;
    }
    let next: Rule[] = [];
    let replaced: boolean = false;
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].id === rule.id) {
        rule.enabled = this.rules[i].enabled;
        next.push(rule);
        replaced = true;
      } else {
        next.push(this.rules[i]);
      }
    }
    if (!replaced) {
      next.push(rule);
    }
    this.rules = next;
    this.editing = false;
    this.message = `已保存规则「${rule.name}」`;
    this.persist();
  }

  applyScenario(temp: number, humidity: number, lux: number, name: string): void {
    this.envTemp = temp;
    this.envHumidity = humidity;
    this.envLux = lux;
    this.message = `已载入${name}，点「执行演练」查看联动`;
  }

  resetAll(): void {
    this.rules = defaultRules();
    this.devices = defaultDevices();
    this.logs = [];
    this.envTemp = 26;
    this.envHumidity = 55;
    this.envLux = 500;
    this.editing = false;
    this.message = '已重置为默认规则与设备状态';
    this.persist();
  }

  deviceLabel(deviceId: string): string {
    return DEVICE_LABELS[targetIndexOf(deviceId)];
  }

  // 说明：标题行必须在 build() 里直接用 Text 写，不能套 @Builder 传字符串参数。
  // @Builder 的参数是值传递，状态变化时不会重新求值，右侧的计数会一直停在首次渲染的数字。

  build() {
    Column() {
      Row() {
        Column() {
          Row({ space: 6 }) {
            Text('寝安').fontSize(22).fontWeight(FontWeight.Bold).fontColor('#16324F')
            Text('·').fontSize(20).fontColor('#8A949F')
            Text('宿舍联动台').fontSize(17).fontWeight(FontWeight.Medium).fontColor('#16324F')
          }
          Text('把「如果……就……」写成规则，让它替你看宿舍').fontSize(11).fontColor('#8A8F99').margin({ top: 2 })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)

        Button('重置').fontSize(12).height(30).padding({ left: 12, right: 12 })
          .backgroundColor('#FBE0EC').fontColor('#9C5B79')
          .onClick(() => this.resetAll())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })

      Scroll() {
        Column({ space: 12 }) {
          // ---------- 环境 ----------
          Column({ space: 10 }) {
            Row() {
              Text('宿舍 Mock 环境').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2430')
              Blank()
              Text(`${this.envTemp}℃ · ${this.envHumidity}% · ${this.envLux}lx`)
                .fontSize(11).fontColor('#8A8F99')
            }.width('100%')

            Row({ space: 8 }) {
              Text('温度').fontSize(12).fontColor('#5A6070').width(32)
              Slider({ value: this.envTemp, min: 10, max: 40, step: 0.5 })
                .layoutWeight(1)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.envTemp = value;
                })
              Text(`${this.envTemp}`).fontSize(12).width(40).textAlign(TextAlign.End)
            }.width('100%')

            Row({ space: 8 }) {
              Text('湿度').fontSize(12).fontColor('#5A6070').width(32)
              Slider({ value: this.envHumidity, min: 0, max: 100, step: 1 })
                .layoutWeight(1)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.envHumidity = value;
                })
              Text(`${this.envHumidity}`).fontSize(12).width(40).textAlign(TextAlign.End)
            }.width('100%')

            Row({ space: 8 }) {
              Text('光照').fontSize(12).fontColor('#5A6070').width(32)
              Slider({ value: this.envLux, min: 0, max: 2000, step: 10 })
                .layoutWeight(1)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.envLux = value;
                })
              Text(`${this.envLux}`).fontSize(12).width(40).textAlign(TextAlign.End)
            }.width('100%')

            Row({ space: 8 }) {
              Button('午休闷热 31℃/35%').fontSize(11).height(28).layoutWeight(1)
                .backgroundColor('#FFF3E6').fontColor('#B76A00')
                .onClick(() => this.applyScenario(31, 35, 200, '「午休闷热」场景（31℃/35%/200lx）'))
              Button('夜读凉爽 22℃/60%').fontSize(11).height(28).layoutWeight(1)
                .backgroundColor('#EAF4FF').fontColor('#1462B4')
                .onClick(() => this.applyScenario(22, 60, 500, '「夜读凉爽」场景（22℃/60%/500lx）'))
            }.width('100%')
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)

          // ---------- 设备 ----------
          Column({ space: 10 }) {
            Row() {
              Text('四台设备').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2430')
              Blank()
              Text('可控 4 类').fontSize(11).fontColor('#8A8F99')
            }.width('100%')
            Row({ space: 8 }) {
              ForEach(this.devices, (dev: DeviceState) => {
                Column({ space: 3 }) {
                  Text(deviceIcon(dev.id)).fontSize(15).opacity(dev.power ? 1 : 0.35)
                  Text(dev.label).fontSize(12).fontColor('#5A6070')
                  Text(dev.power ? '开' : '关')
                    .fontSize(18).fontWeight(FontWeight.Bold)
                    .fontColor(dev.power ? '#BE3A6E' : '#A99AA0')
                  Text(`${dev.level}档`).fontSize(10).fontColor('#9AA0A6')
                }
                .layoutWeight(1).padding({ top: 10, bottom: 10 })
                .backgroundColor(dev.power ? '#FCE3F0' : '#F8F1F5')
                .borderRadius(10)
              }, (dev: DeviceState) => `${dev.id}-${dev.power}-${dev.level}`)
            }.width('100%')
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)

          // ---------- 操作 ----------
          Column({ space: 8 }) {
            Row({ space: 10 }) {
              Button('执行演练').layoutWeight(1).height(42).fontSize(15)
                .backgroundColor('#2F6BFF')
                .onClick(() => this.run())
              Button('新增规则').layoutWeight(1).height(42).fontSize(15)
                .backgroundColor('#FBE0EC').fontColor('#8A4F6B')
                .onClick(() => this.openNew())
            }.width('100%')
            Text(this.message).fontSize(11).fontColor('#6B7280').width('100%')
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)

          // ---------- 编辑表单 ----------
          if (this.editing) {
            Column({ space: 10 }) {
              Row() {
                Text(this.editId === '' ? '新增规则' : '编辑规则')
                  .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2430')
                Blank()
                Text('保存前会做参数校验').fontSize(11).fontColor('#8A8F99')
              }.width('100%')

              TextInput({ text: this.editName, placeholder: '规则名称，如：高温开空调' })
                .fontSize(13).height(38)
                .onChange((value: string) => {
                  this.editName = value;
                })

              Row({ space: 8 }) {
                Text('条件1').fontSize(12).fontColor('#5A6070').width(38)
                Button('温度').fontSize(12).height(30).layoutWeight(1)
                  .backgroundColor(this.editMetricIndex === 0 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editMetricIndex === 0 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editMetricIndex = 0;
                  })
                Button('湿度').fontSize(12).height(30).layoutWeight(1)
                  .backgroundColor(this.editMetricIndex === 1 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editMetricIndex === 1 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editMetricIndex = 1;
                  })
                Button('光照').fontSize(12).height(30).layoutWeight(1)
                  .backgroundColor(this.editMetricIndex === 2 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editMetricIndex === 2 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editMetricIndex = 2;
                  })
              }.width('100%')

              Row({ space: 8 }) {
                Button('≥').fontSize(12).height(30).width(56)
                  .backgroundColor(this.editOpIndex === 0 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editOpIndex === 0 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editOpIndex = 0;
                  })
                Button('≤').fontSize(12).height(30).width(56)
                  .backgroundColor(this.editOpIndex === 1 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editOpIndex === 1 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editOpIndex = 1;
                  })
                TextInput({ text: this.editValue, placeholder: '阈值' })
                  .type(InputType.Number).fontSize(13).height(36).layoutWeight(1)
                  .onChange((value: string) => {
                    this.editValue = value;
                  })
              }.width('100%')

              Row({ space: 8 }) {
                Text('再加一个条件（与）').fontSize(12).fontColor('#5A6070').layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.useSecond })
                  .width(44).height(26)
                  .onChange((isOn: boolean) => {
                    this.useSecond = isOn;
                  })
              }.width('100%')

              if (this.useSecond) {
                Row({ space: 8 }) {
                  Text('条件2').fontSize(12).fontColor('#5A6070').width(38)
                  Button('温度').fontSize(12).height(30).layoutWeight(1)
                    .backgroundColor(this.editMetric2Index === 0 ? '#2F6BFF' : '#EEF0F4')
                    .fontColor(this.editMetric2Index === 0 ? Color.White : '#2F3542')
                    .onClick(() => {
                      this.editMetric2Index = 0;
                    })
                  Button('湿度').fontSize(12).height(30).layoutWeight(1)
                    .backgroundColor(this.editMetric2Index === 1 ? '#2F6BFF' : '#EEF0F4')
                    .fontColor(this.editMetric2Index === 1 ? Color.White : '#2F3542')
                    .onClick(() => {
                      this.editMetric2Index = 1;
                    })
                  Button('光照').fontSize(12).height(30).layoutWeight(1)
                    .backgroundColor(this.editMetric2Index === 2 ? '#2F6BFF' : '#EEF0F4')
                    .fontColor(this.editMetric2Index === 2 ? Color.White : '#2F3542')
                    .onClick(() => {
                      this.editMetric2Index = 2;
                    })
                }.width('100%')

                Row({ space: 8 }) {
                  Button('≥').fontSize(12).height(30).width(56)
                    .backgroundColor(this.editOp2Index === 0 ? '#2F6BFF' : '#EEF0F4')
                    .fontColor(this.editOp2Index === 0 ? Color.White : '#2F3542')
                    .onClick(() => {
                      this.editOp2Index = 0;
                    })
                  Button('≤').fontSize(12).height(30).width(56)
                    .backgroundColor(this.editOp2Index === 1 ? '#2F6BFF' : '#EEF0F4')
                    .fontColor(this.editOp2Index === 1 ? Color.White : '#2F3542')
                    .onClick(() => {
                      this.editOp2Index = 1;
                    })
                  TextInput({ text: this.editValue2, placeholder: '阈值' })
                    .type(InputType.Number).fontSize(13).height(36).layoutWeight(1)
                    .onChange((value: string) => {
                      this.editValue2 = value;
                    })
                }.width('100%')
              }

              Row({ space: 8 }) {
                Text('动作').fontSize(12).fontColor('#5A6070').width(38)
                Button('书房灯').fontSize(11).height(30).layoutWeight(1)
                  .backgroundColor(this.editTargetIndex === 0 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editTargetIndex === 0 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editTargetIndex = 0;
                  })
                Button('空调').fontSize(11).height(30).layoutWeight(1)
                  .backgroundColor(this.editTargetIndex === 1 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editTargetIndex === 1 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editTargetIndex = 1;
                  })
                Button('加湿器').fontSize(11).height(30).layoutWeight(1)
                  .backgroundColor(this.editTargetIndex === 2 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editTargetIndex === 2 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editTargetIndex = 2;
                  })
                Button('窗帘').fontSize(11).height(30).layoutWeight(1)
                  .backgroundColor(this.editTargetIndex === 3 ? '#2F6BFF' : '#EEF0F4')
                  .fontColor(this.editTargetIndex === 3 ? Color.White : '#2F3542')
                  .onClick(() => {
                    this.editTargetIndex = 3;
                  })
              }.width('100%')

              Row({ space: 10 }) {
                Text('开/关').fontSize(12).fontColor('#5A6070')
                Toggle({ type: ToggleType.Switch, isOn: this.editPower })
                  .width(44).height(26)
                  .onChange((isOn: boolean) => {
                    this.editPower = isOn;
                  })
                Text('档位').fontSize(12).fontColor('#5A6070').margin({ left: 10 })
                TextInput({ text: this.editLevel, placeholder: '0-100' })
                  .type(InputType.Number).fontSize(13).height(34).width(70)
                  .onChange((value: string) => {
                    this.editLevel = value;
                  })
                Text('优先级').fontSize(12).fontColor('#5A6070').margin({ left: 10 })
                TextInput({ text: this.editPriority, placeholder: '大者优先' })
                  .type(InputType.Number).fontSize(13).height(34).width(70)
                  .onChange((value: string) => {
                    this.editPriority = value;
                  })
              }.width('100%')

              Row({ space: 10 }) {
                Button('取消').layoutWeight(1).height(38).fontSize(14)
                  .backgroundColor('#FBE0EC').fontColor('#8A4F6B')
                  .onClick(() => {
                    this.editing = false;
                  })
                Button('保存规则').layoutWeight(1).height(38).fontSize(14)
                  .backgroundColor('#2F6BFF')
                  .onClick(() => this.saveDraft())
              }.width('100%')
            }
            .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)
          }

          // ---------- 规则 ----------
          Column({ space: 10 }) {
            Row() {
              Text('我的规则库').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2430')
              Blank()
              Text(`共 ${this.rules.length} 条`).fontSize(11).fontColor('#8A8F99')
            }.width('100%')

            ForEach(this.rules, (rule: Rule) => {
              Column({ space: 6 }) {
                Row() {
                  Text(rule.name).fontSize(14).fontWeight(FontWeight.Medium).layoutWeight(1)
                  Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
                    .width(44).height(26)
                    .onChange((isOn: boolean) => {
                      this.toggleRule(rule.id, isOn);
                    })
                }.width('100%')

                Text(rule.conditionText()).fontSize(12).fontColor('#6B7280').width('100%')

                Row() {
                  Text(`优先级 ${rule.priority} · ${this.deviceLabel(rule.targetId)} → ${rule.targetPower ? '开' : '关'} ${rule.targetLevel}档`)
                    .fontSize(11).fontColor('#9AA0A6').layoutWeight(1)
                  Text('编辑').fontSize(12).fontColor('#2F6BFF')
                    .onClick(() => this.openEdit(rule))
                  Text('删除').fontSize(12).fontColor('#D93F3F').margin({ left: 10 })
                    .onClick(() => this.deleteRule(rule.id))
                }.width('100%')
              }
              .width('100%').padding(12)
              .backgroundColor(Color.White)
              .borderRadius(10)
              .border({ width: { left: 4 }, color: priorityColor(rule.priority) })
              .opacity(rule.enabled ? 1 : 0.55)
            }, (rule: Rule) => `${rule.id}-${rule.enabled}`)
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)

          // ---------- 日志 ----------
          Column({ space: 10 }) {
            Row() {
              Text('联动流水').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2430')
              Blank()
              Text(this.logs.length === 0 ? '尚未演练' : `按顺序 ${this.logs.length} 条`)
                .fontSize(11).fontColor('#8A8F99')
            }.width('100%')

            if (this.logs.length === 0) {
              Text('点「执行演练」后，这里会按顺序记录触发条件、设备变化与冲突处理')
                .fontSize(11).fontColor('#9AA0A6').width('100%')
            }

            ForEach(this.logs, (log: LogEntry) => {
              Column({ space: 3 }) {
                Row({ space: 8 }) {
                  Text(`${log.seq}`).fontSize(11).fontColor('#FFFFFF').width(18).height(18)
                    .textAlign(TextAlign.Center)
                    .borderRadius(9)
                    .backgroundColor(log.status === LogStatus.CONFLICT ? '#D98E04' : '#B8BFC9')
                  Text(log.ruleName).fontSize(12).fontWeight(FontWeight.Medium).layoutWeight(1)
                  Text(statusText(log.status)).fontSize(10).fontColor(statusColor(log.status))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(8)
                    .backgroundColor(statusBg(log.status))
                }.width('100%')
                Text(log.reason).fontSize(11).fontColor('#6B7280').width('100%')
                if (log.before !== '' && log.after !== '') {
                  Text(`${log.before} → ${log.after}`).fontSize(11).fontColor('#9AA0A6').width('100%')
                }
              }
              .width('100%').padding({ left: 6, right: 6, top: 6, bottom: 6 })
              .borderRadius(8)
              .backgroundColor(log.status === LogStatus.CONFLICT ? '#FFFAF0' : '#FFFFFF')
              .border({ width: { bottom: 1 }, color: '#F0F1F4' })
            }, (log: LogEntry) => `${log.seq}-${log.ruleId}-${log.status}`)
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FDEBF3')
  }
}
