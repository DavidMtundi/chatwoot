<script setup>
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { CATEGORY_DESCRIPTION_LIMIT, MAX_CATEGORIES } from '../constants';

defineProps({
  labels: { type: Array, required: true },
});

const categories = defineModel({ type: Array, required: true });

const { t } = useI18n();

const updateCategory = (index, changes) => {
  categories.value = categories.value.map((category, position) =>
    position === index ? { ...category, ...changes } : category
  );
};

const addCategory = () => {
  categories.value = [...categories.value, { name: '', value: '' }];
};

const removeCategory = index => {
  categories.value = categories.value.filter(
    (_, position) => position !== index
  );
};
</script>

<template>
  <div class="flex flex-col gap-3">
    <p v-if="!labels.length" class="mb-0 text-sm text-n-amber-11">
      {{ t('WORKFLOWS.AI_SORT.NO_LABELS') }}
    </p>
    <div
      v-for="(category, index) in categories"
      :key="index"
      class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
    >
      <div class="flex items-center gap-2">
        <select
          :value="category.name"
          class="flex-1 mb-0"
          :aria-label="t('WORKFLOWS.AI_SORT.LABEL')"
          @change="updateCategory(index, { name: $event.target.value })"
        >
          <option value="" disabled>
            {{ t('WORKFLOWS.AI_SORT.LABEL') }}
          </option>
          <option v-for="label in labels" :key="label.id" :value="label.id">
            {{ label.name }}
          </option>
        </select>
        <Button
          ghost
          slate
          sm
          icon="i-lucide-x"
          :aria-label="t('WORKFLOWS.AI_SORT.REMOVE')"
          @click="removeCategory(index)"
        />
      </div>
      <Input
        :model-value="category.value"
        size="sm"
        :maxlength="CATEGORY_DESCRIPTION_LIMIT"
        :placeholder="t('WORKFLOWS.AI_SORT.DESCRIPTION')"
        :aria-label="t('WORKFLOWS.AI_SORT.DESCRIPTION')"
        @update:model-value="value => updateCategory(index, { value })"
      />
    </div>
    <div v-if="categories.length < MAX_CATEGORIES">
      <Button
        icon="i-lucide-plus"
        blue
        faded
        sm
        :label="t('WORKFLOWS.AI_SORT.ADD')"
        @click="addCategory"
      />
    </div>
  </div>
</template>
