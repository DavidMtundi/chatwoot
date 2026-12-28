<script setup>
import { useI18n } from 'vue-i18n';
import PairList from './PairList.vue';

const details = defineModel({ type: Array, required: true });

const { t } = useI18n();
</script>

<template>
  <div class="flex flex-col gap-2">
    <p class="mb-0 text-xs text-n-slate-11">
      {{ t('WORKFLOWS.DETAILS.EXAMPLES_HELP') }}
    </p>
    <PairList
      v-model="details"
      :name-label="t('WORKFLOWS.DETAILS.NAME')"
      :value-label="t('WORKFLOWS.DETAILS.EXAMPLES')"
      :add-label="t('WORKFLOWS.DETAILS.ADD')"
    />
  </div>
</template>
