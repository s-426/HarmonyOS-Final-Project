import ruleEngineTest from './RuleEngine.test';
import ruleCodecTest from './RuleCodec.test';
import ruleValidatorTest from './RuleValidator.test';

export default function testsuite() {
  ruleEngineTest();
  ruleCodecTest();
  ruleValidatorTest();
}
