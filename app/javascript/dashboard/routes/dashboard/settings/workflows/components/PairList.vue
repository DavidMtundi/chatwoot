<script setup>
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';

defineProps({
  nameLabel: { type: String, required: true },
  addLabel: { type: String, required: true },
  valueLabel: { type: String, default: '' },
  // Hides the values, for API keys.
  secret: { type: Boolean, default: false },
});

const pairs = defineModel({ type: Array, required: true });

const { t } = useI18n();

const updatePair = (index, changes) => {
  pairs.value = pairs.value.map((pair, position) =>
    position === index ? { ...pair, ...changes } : pair
  );
};

const addPair = () => {
  pairs.value = [...pairs.value, { name: '', value: '' }];
};

const removePair = index => {
  pairs.value = pairs.value.filter((_, position) => position !== index);
};
</script>

<template>
  <div class="flex flex-col gap-2">
    <div
      v-for="(pair, index) in pairs"
      :key="index"
      class="flex items-center gap-2"
    >
      <Input
        :model-value="pair.name"
        size="sm"
        class="flex-1"
        :placeholder="nameLabel"
        :aria-label="nameLabel"
        @update:model-value="name => updatePair(index, { name })"
      />
      <Input
        :model-value="pair.value"
        size="sm"
        class="flex-1"
        :type="secret ? 'password' : 'text'"
        :autocomplete="secret ? 'new-password' : 'off'"
        :placeholder="valueLabel || t('WORKFLOWS.API_CALL.VALUE')"
        :aria-label="valueLabel || t('WORKFLOWS.API_CALL.VALUE')"
        @update:model-value="value => updatePair(index, { value })"
      />
      <Button
        ghost
        slate
        sm
        icon="i-lucide-x"
        :aria-label="t('WORKFLOWS.API_CALL.REMOVE')"
        @click="removePair(index)"
      />
    </div>
    <div>
      <Button
        icon="i-lucide-plus"
        blue
        faded
        sm
        :label="addLabel"
        @click="addPair"
      />
    </div>
  </div>
</template>
