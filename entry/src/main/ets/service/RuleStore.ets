import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const STORE_NAME: string = 'smart_dorm_lab';

/**
 * Preferences 持久化入口。
 * 每次读写都取一次 Preferences 实例（系统内部有缓存），避免静态字段的 null 判断。
 */
export class RuleStore {
  static async write(context: common.UIAbilityContext, key: string, value: string): Promise<void> {
    let store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await store.put(key, value);
    await store.flush();
  }

  static async read(context: common.UIAbilityContext, key: string, defValue: string): Promise<string> {
    let store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    let value: preferences.ValueType = await store.get(key, defValue);
    return value as string;
  }
}
