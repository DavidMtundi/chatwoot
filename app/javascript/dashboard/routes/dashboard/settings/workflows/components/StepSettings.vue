<script setup>
import { ref, useTemplateRef, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import ConditionRow from 'dashboard/components-next/filter/ConditionRow.vue';
import DurationInput from 'dashboard/components-next/input/DurationInput.vue';
import { DURATION_UNITS } from 'dashboard/components-next/input/constants';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';
import AutomationActionInput from 'dashboard/components/widgets/AutomationActionInput.vue';
import {
  generateAutomationPayload,
  showActionInput,
} from 'dashboard/helper/automationHelper';
import { defaultConditions } from 'dashboard/helper/workflowGraph';
import ApiCallSettings from './ApiCallSettings.vue';
import CategoriesSettings from './CategoriesSettings.vue';
import DetailsSettings from './DetailsSettings.vue';
import {
  ANSWER_MATCHES,
  GUIDANCE_LIMIT,
  MAX_WAIT_MINUTES,
  REPLIED_BY,
  STEP_TYPES,
} from '../constants';

const props = defineProps({
  step: { type: Object, required: true },
  eventName: { type: String, required: true },
  options: { type: Object, required: true },
});

const emit = defineEmits(['update', 'remove']);

const MISSING_DETAILS = '{{missing_details}}';
const ANSWER = '{{answer}}';

const { t } = useI18n();
const { filterTypes, actionTypes, getActionDropdownValues } = props.options;

const unitFor = minutes => {
  if (minutes % 1440 === 0) return DURATION_UNITS.DAYS;
  if (minutes % 60 === 0) return DURATION_UNITS.HOURS;
  return DURATION_UNITS.MINUTES;
};

// The parent remounts this form for each step, so it reads the saved step once and then only
// reports changes back.
const form = ref(props.options.toForm(props.step));
const minutes = ref(props.step.minutes);
const unit = ref(unitFor(props.step.minutes));
const repliedBy = ref(props.step.by);
const conditionRows = useTemplateRef('conditionRows');

const customAttributeType = key => {
  const { attributeModel } = filterTypes.value.find(
    ({ attributeKey }) => attributeKey === key
  );
  return attributeModel === 'standard' ? '' : attributeModel;
};

watch(
  form,
  () => {
    const { conditions, actions } = generateAutomationPayload(form.value);
    if (props.step.type === STEP_TYPES.CONDITION) {
      emit('update', {
        conditions: conditions.map(condition => ({
          ...condition,
          custom_attribute_type: customAttributeType(condition.attribute_key),
        })),
      });
    } else {
      emit('update', actions[0]);
    }
  },
  { deep: true }
);

watch(minutes, value => emit('update', { minutes: value }));
watch(repliedBy, value => emit('update', { by: value }));

const addCondition = () => {
  form.value.conditions.push({
    ...defaultConditions(props.eventName)[0],
    query_operator: 'and',
  });
};

const removeCondition = index => {
  if (form.value.conditions.length > 1) form.value.conditions.splice(index, 1);
};

const resetAction = () => {
  form.value.actions[0].action_params = [];
};

const showErrors = () =>
  conditionRows.value?.forEach(condition => condition.validate());

defineExpose({ showErrors });
</script>

<template>
  <div class="flex flex-col gap-4">
    <template v-if="step.type === STEP_TYPES.CONDITION">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.SETTINGS.CONDITION_HELP') }}
      </p>
      <ul class="grid gap-4 p-0 m-0 list-none">
        <template v-for="(condition, index) in form.conditions" :key="index">
          <ConditionRow
            v-if="index === 0"
            ref="conditionRows"
            v-model:attribute-key="condition.attribute_key"
            v-model:filter-operator="condition.filter_operator"
            v-model:values="condition.values"
            :filter-types="filterTypes"
            @remove="removeCondition(index)"
          />
          <ConditionRow
            v-else
            ref="conditionRows"
            v-model:attribute-key="condition.attribute_key"
            v-model:filter-operator="condition.filter_operator"
            v-model:query-operator="form.conditions[index - 1].query_operator"
            v-model:values="condition.values"
            :filter-types="filterTypes"
            show-query-operator
            @remove="removeCondition(index)"
          />
        </template>
      </ul>
      <div>
        <NextButton
          icon="i-lucide-plus"
          blue
          faded
          sm
          :label="t('WORKFLOWS.SETTINGS.ADD_CONDITION')"
          @click="addCondition"
        />
      </div>
    </template>

    <AutomationActionInput
      v-else-if="step.type === STEP_TYPES.ACTION"
      v-model="form.actions[0]"
      is-macro
      :action-types="actionTypes"
      :dropdown-values="getActionDropdownValues(form.actions[0].action_name)"
      :show-action-input="
        showActionInput(actionTypes, form.actions[0].action_name)
      "
      @reset-action="resetAction"
    />

    <template v-else-if="step.type === STEP_TYPES.WAIT">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.SETTINGS.WAIT_HELP') }}
      </p>
      <div class="flex items-center gap-2">
        <DurationInput
          v-model="minutes"
          v-model:unit="unit"
          :min="1"
          :max="MAX_WAIT_MINUTES"
        />
      </div>
    </template>

    <template v-else-if="step.type === STEP_TYPES.REPLIED">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.SETTINGS.REPLIED_HELP') }}
      </p>
      <select v-model="repliedBy" class="mb-0">
        <option v-for="author in REPLIED_BY" :key="author" :value="author">
          {{ t(`WORKFLOWS.REPLIED_BY.${author.toUpperCase()}`) }}
        </option>
      </select>
    </template>

    <template v-else-if="step.type === STEP_TYPES.DETAILS">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.DETAILS.HELP', { variable: MISSING_DETAILS }) }}
      </p>
      <DetailsSettings
        :model-value="step.details"
        @update:model-value="details => emit('update', { details })"
      />
    </template>

    <template v-else-if="step.type === STEP_TYPES.ANSWER">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.ANSWER.HELP', { variable: ANSWER }) }}
      </p>
      <select
        :value="step.match"
        class="mb-0"
        @change="emit('update', { match: $event.target.value })"
      >
        <option v-for="match in ANSWER_MATCHES" :key="match" :value="match">
          {{ t(`WORKFLOWS.ANSWER.${match.toUpperCase()}`) }}
        </option>
      </select>
    </template>

    <ApiCallSettings
      v-else-if="step.type === STEP_TYPES.API_CALL"
      :step="step"
      @update="changes => emit('update', changes)"
    />

    <template v-else-if="step.type === STEP_TYPES.AI_SORT">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.AI_SORT.HELP') }}
      </p>
      <CategoriesSettings
        :model-value="step.categories"
        :labels="getActionDropdownValues('add_label')"
        @update:model-value="categories => emit('update', { categories })"
      />
      <p class="mb-0 text-xs text-n-slate-11">
        {{ t('WORKFLOWS.SETTINGS.AI_ACCOUNT') }}
      </p>
    </template>

    <template v-else-if="step.type === STEP_TYPES.AI_DRAFT">
      <p class="mb-0 text-sm text-n-slate-11">
        {{ t('WORKFLOWS.AI_DRAFT.HELP') }}
      </p>
      <TextArea
        :model-value="step.guidance"
        :label="t('WORKFLOWS.AI_DRAFT.GUIDANCE')"
        :placeholder="t('WORKFLOWS.AI_DRAFT.GUIDANCE_PLACEHOLDER')"
        :max-length="GUIDANCE_LIMIT"
        show-character-count
        auto-height
        @update:model-value="guidance => emit('update', { guidance })"
      />
      <p class="mb-0 text-xs text-n-slate-11">
        {{ t('WORKFLOWS.SETTINGS.AI_ACCOUNT') }}
      </p>
    </template>

    <p v-else class="mb-0 text-sm text-n-slate-11">
      {{ t('WORKFLOWS.SETTINGS.BUSINESS_HOURS_HELP') }}
    </p>

    <div class="pt-4 border-t border-n-weak">
      <NextButton
        icon="i-lucide-trash"
        ruby
        faded
        sm
        :label="t('WORKFLOWS.SETTINGS.REMOVE_STEP')"
        @click="emit('remove')"
      />
    </div>
  </div>
</template>
