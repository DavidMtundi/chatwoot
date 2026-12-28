<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Input from 'dashboard/components-next/input/Input.vue';
import PairList from './PairList.vue';
import { API_DATA, API_METHODS, API_QUERY_METHODS } from '../constants';

const props = defineProps({
  step: { type: Object, required: true },
});

const emit = defineEmits(['update']);

const { t } = useI18n();

const HEADER_EXAMPLE = { name: 'Authorization', value: 'Bearer your-key' };
const FIELD_EXAMPLES =
  '{{contact.email}}, {{contact.phone_number}}, {{conversation.id}}, {{message.content}}';
const REPLY_EXAMPLE = {
  name: 'reference',
  variable: '{{reply.reference}}',
  nested: '{{reply.refund.id}}',
};

const setting = key =>
  computed({
    get: () => props.step[key],
    set: value => emit('update', { [key]: value }),
  });

const method = setting('method');
const url = setting('url');
const headers = setting('headers');
const data = setting('data');
const fields = setting('fields');

const usesQuery = computed(() => API_QUERY_METHODS.includes(method.value));
const sendsFields = computed(
  () => usesQuery.value || data.value === API_DATA.FIELDS
);
</script>

<template>
  <p class="mb-0 text-sm text-n-slate-11">
    {{ t('WORKFLOWS.API_CALL.HELP') }}
  </p>
  <label class="mb-0">
    {{ t('WORKFLOWS.API_CALL.METHOD') }}
    <select v-model="method" class="mt-1 mb-0">
      <option v-for="name in API_METHODS" :key="name" :value="name">
        {{ name }}
      </option>
    </select>
  </label>
  <Input
    v-model="url"
    :label="t('WORKFLOWS.API_CALL.URL')"
    :placeholder="t('WORKFLOWS.API_CALL.URL_PLACEHOLDER')"
  />

  <section class="flex flex-col gap-2">
    <h4 class="mb-0 text-heading-3 text-n-slate-12">
      {{ t('WORKFLOWS.API_CALL.HEADERS') }}
    </h4>
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('WORKFLOWS.API_CALL.HEADERS_HELP', HEADER_EXAMPLE) }}
    </p>
    <PairList
      v-model="headers"
      secret
      :name-label="t('WORKFLOWS.API_CALL.HEADER_NAME')"
      :add-label="t('WORKFLOWS.API_CALL.ADD_HEADER')"
    />
  </section>

  <label v-if="!usesQuery" class="mb-0">
    {{ t('WORKFLOWS.API_CALL.DATA') }}
    <select v-model="data" class="mt-1 mb-0">
      <option :value="API_DATA.FIELDS">
        {{ t('WORKFLOWS.API_CALL.DATA_FIELDS') }}
      </option>
      <option :value="API_DATA.CONVERSATION">
        {{ t('WORKFLOWS.API_CALL.DATA_CONVERSATION') }}
      </option>
    </select>
  </label>

  <section v-if="sendsFields" class="flex flex-col gap-2">
    <h4 class="mb-0 text-heading-3 text-n-slate-12">
      {{ t('WORKFLOWS.API_CALL.FIELDS') }}
    </h4>
    <p class="mb-0 text-xs break-words text-n-slate-11">
      {{ t('WORKFLOWS.API_CALL.FIELDS_HELP', { variables: FIELD_EXAMPLES }) }}
    </p>
    <p v-if="usesQuery" class="mb-0 text-xs text-n-slate-11">
      {{ t('WORKFLOWS.API_CALL.QUERY_HELP') }}
    </p>
    <PairList
      v-model="fields"
      :name-label="t('WORKFLOWS.API_CALL.FIELD_NAME')"
      :add-label="t('WORKFLOWS.API_CALL.ADD_FIELD')"
    />
  </section>

  <section class="flex flex-col gap-1">
    <h4 class="mb-0 text-heading-3 text-n-slate-12">
      {{ t('WORKFLOWS.API_CALL.REPLY') }}
    </h4>
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('WORKFLOWS.API_CALL.REPLY_HELP', REPLY_EXAMPLE) }}
    </p>
  </section>
</template>
