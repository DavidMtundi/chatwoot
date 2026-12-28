<script setup>
import { computed, ref, useTemplateRef, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useEventListener } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';
import {
  canConnect,
  connect,
  connectionPath,
  connectionsOf,
  disconnect,
  isIncomplete,
  outputsOf,
  portPosition,
  positionOf,
  reachableIds,
  updateStep,
} from 'dashboard/helper/workflowGraph';
import {
  CANVAS_PADDING,
  CARD_HEIGHT,
  CARD_WIDTH,
  MAX_STEPS,
  STEP_ICONS,
  STEP_TYPES,
  TRIGGER_ID,
  TRIGGER_POSITION,
} from '../constants';
import WorkflowCard from './WorkflowCard.vue';

const props = defineProps({
  options: { type: Object, required: true },
  triggerLabel: { type: String, required: true },
  selectedId: { type: String, default: null },
  outcomes: { type: Object, default: () => ({}) },
});

const emit = defineEmits(['select', 'add', 'rejected']);
const definition = defineModel({ type: Object, required: true });

// Pointer travel, in pixels, below which a press counts as a click.
const DRAG_THRESHOLD = 4;

const { t } = useI18n();
const plane = useTemplateRef('plane');
const stepMenu = useTemplateRef('stepMenu');
const drag = ref(null);
const wasDragged = ref(false);
const menuSource = ref(null);

const actionTypes = computed(() => props.options.actionTypes.value);
const reachable = computed(() => reachableIds(definition.value));

const size = computed(() => {
  const positions = [
    TRIGGER_POSITION,
    ...definition.value.steps.map(step => step.position),
  ];
  return {
    width:
      Math.max(...positions.map(({ x }) => x)) + CARD_WIDTH + CANVAS_PADDING,
    height:
      Math.max(...positions.map(({ y }) => y)) + CARD_HEIGHT + CANVAS_PADDING,
  };
});

const cardStyle = ({ x, y }) => ({
  left: `${x}px`,
  top: `${y}px`,
  width: `${CARD_WIDTH}px`,
  height: `${CARD_HEIGHT}px`,
});

const sourcePoint = ({ stepId, output }) =>
  portPosition(positionOf(definition.value, stepId), output);

const ports = computed(() =>
  [
    { stepId: TRIGGER_ID, output: 'next' },
    ...definition.value.steps.flatMap(step =>
      outputsOf(step).map(output => ({ stepId: step.id, output }))
    ),
  ].map(source => ({
    ...source,
    key: `${source.stepId}:${source.output}`,
    point: sourcePoint(source),
  }))
);

const connections = computed(() =>
  connectionsOf(definition.value).map(connection => {
    const start = sourcePoint(connection);
    const target = positionOf(definition.value, connection.targetId);
    const end = { x: target.x + CARD_WIDTH / 2, y: target.y };
    return {
      ...connection,
      key: `${connection.stepId}:${connection.output}`,
      path: connectionPath(start, end),
      middle: { x: (start.x + end.x) / 2, y: (start.y + end.y) / 2 },
    };
  })
);

const draftPath = computed(() =>
  drag.value?.source && drag.value.point
    ? connectionPath(sourcePoint(drag.value.source), drag.value.point)
    : null
);

const stepMenuItems = computed(() =>
  Object.values(STEP_TYPES).map(type => ({
    label: t(`WORKFLOWS.STEPS.${type.toUpperCase()}`),
    value: type,
    action: 'add',
    icon: STEP_ICONS[type],
  }))
);

// Opening the settings panel narrows the canvas, which can hide the step being edited.
watch(
  () => props.selectedId,
  id => {
    plane.value
      .querySelector(`[data-step-id="${id}"]`)
      ?.scrollIntoView({ block: 'nearest', inline: 'center' });
  },
  { flush: 'post' }
);

// The menu opens below its step, which can be past the visible part of the canvas.
watch(
  menuSource,
  () => {
    stepMenu.value?.$el.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  },
  { flush: 'post' }
);

const planePoint = event => {
  const { left, top } = plane.value.getBoundingClientRect();
  return { x: event.clientX - left, y: event.clientY - top };
};

const startDrag = (event, details) => {
  if (event.button !== 0) return;
  wasDragged.value = false;
  drag.value = { ...details, origin: planePoint(event) };
};

const startMove = (event, step) =>
  startDrag(event, { stepId: step.id, position: step.position });

const startConnection = (event, source) => startDrag(event, { source });

useEventListener(window, 'pointermove', event => {
  if (!drag.value) return;

  const { origin, stepId, position } = drag.value;
  const point = planePoint(event);
  const offset = { x: point.x - origin.x, y: point.y - origin.y };
  if (!wasDragged.value && Math.hypot(offset.x, offset.y) < DRAG_THRESHOLD) {
    return;
  }

  wasDragged.value = true;
  if (stepId) {
    definition.value = updateStep(definition.value, stepId, {
      position: {
        x: Math.max(0, Math.round(position.x + offset.x)),
        y: Math.max(0, Math.round(position.y + offset.y)),
      },
    });
  } else {
    drag.value.point = point;
  }
});

const finishConnection = (event, source) => {
  const targetId = document
    .elementFromPoint(event.clientX, event.clientY)
    ?.closest('[data-step-id]')?.dataset.stepId;
  if (!targetId || targetId === source.stepId) return;

  if (canConnect(definition.value, source, targetId)) {
    definition.value = connect(definition.value, source, targetId);
  } else {
    emit('rejected');
  }
};

useEventListener(window, 'pointerup', event => {
  const { source } = drag.value || {};
  drag.value = null;
  if (source && wasDragged.value) finishConnection(event, source);
});

useEventListener(window, 'pointercancel', () => {
  drag.value = null;
});

// A drag also ends in a click on the element it started from; only a real click selects.
const onCardClick = id => {
  if (!wasDragged.value) emit('select', id);
  wasDragged.value = false;
};

const onPortClick = source => {
  if (!wasDragged.value && definition.value.steps.length < MAX_STEPS) {
    menuSource.value = source;
  }
  wasDragged.value = false;
};

const onAddStep = ({ value }) => {
  emit('add', { source: menuSource.value, type: value });
  menuSource.value = null;
};
</script>

<template>
  <!-- Positions are screen coordinates, so the canvas keeps one direction in every language. -->
  <div class="relative flex-1 min-w-0 overflow-auto bg-n-surface-1" dir="ltr">
    <div
      ref="plane"
      class="relative min-w-full min-h-full"
      :style="{ width: `${size.width}px`, height: `${size.height}px` }"
    >
      <svg
        class="absolute inset-0 w-full h-full pointer-events-none text-n-slate-8"
        aria-hidden="true"
      >
        <path
          v-for="connection in connections"
          :key="connection.key"
          :d="connection.path"
          fill="none"
          stroke="currentColor"
          stroke-width="2"
        />
        <path
          v-if="draftPath"
          :d="draftPath"
          class="text-n-brand"
          fill="none"
          stroke="currentColor"
          stroke-width="2"
          stroke-dasharray="6 4"
        />
      </svg>

      <WorkflowCard
        is-trigger
        icon="i-lucide-play"
        :title="triggerLabel"
        :subtitle="t('WORKFLOWS.CANVAS.TRIGGER')"
        :selected="selectedId === TRIGGER_ID"
        :style="cardStyle(TRIGGER_POSITION)"
        @click="emit('select', TRIGGER_ID)"
      />
      <WorkflowCard
        v-for="step in definition.steps"
        :key="step.id"
        :data-step-id="step.id"
        :title="options.stepTitle(step)"
        :subtitle="options.describeStep(step)"
        :icon="options.stepIcon(step)"
        :selected="selectedId === step.id"
        :incomplete="isIncomplete(step, actionTypes)"
        :unreachable="!reachable.has(step.id)"
        :outcome="outcomes[step.id]"
        :style="cardStyle(step.position)"
        @pointerdown="startMove($event, step)"
        @click="onCardClick(step.id)"
      />

      <button
        v-for="connection in connections"
        :key="connection.key"
        v-tooltip="t('WORKFLOWS.CANVAS.DISCONNECT')"
        type="button"
        class="absolute flex items-center justify-center p-0 -translate-x-1/2 -translate-y-1/2 rounded-full opacity-40 size-5 bg-n-solid-3 text-n-slate-11 hover:opacity-100 hover:text-n-ruby-11 focus-visible:opacity-100"
        :aria-label="t('WORKFLOWS.CANVAS.DISCONNECT')"
        :style="{
          left: `${connection.middle.x}px`,
          top: `${connection.middle.y}px`,
        }"
        @click="definition = disconnect(definition, connection)"
      >
        <Icon icon="i-lucide-x" class="size-3" />
      </button>

      <div
        v-for="port in ports"
        :key="port.key"
        class="absolute flex items-center gap-1 -translate-x-1/2 -translate-y-1/2"
        :style="{ left: `${port.point.x}px`, top: `${port.point.y}px` }"
      >
        <button
          type="button"
          class="flex items-center justify-center gap-1 px-1 text-xs font-medium text-white rounded-full h-6 min-w-6 bg-n-brand touch-none cursor-crosshair hover:brightness-110"
          :aria-label="t('WORKFLOWS.CANVAS.ADD_STEP')"
          @pointerdown="startConnection($event, port)"
          @click="onPortClick(port)"
        >
          <span v-if="port.output !== 'next'" class="ps-1.5">
            {{ t(`WORKFLOWS.OUTCOMES.${port.output.toUpperCase()}`) }}
          </span>
          <Icon icon="i-lucide-plus" class="size-3.5" />
        </button>
      </div>

      <div
        v-if="menuSource"
        v-on-click-outside="() => (menuSource = null)"
        class="absolute z-20 mt-4"
        :style="{
          left: `${menuSource.point.x}px`,
          top: `${menuSource.point.y}px`,
        }"
      >
        <DropdownMenu
          ref="stepMenu"
          :menu-items="stepMenuItems"
          class="w-56"
          @action="onAddStep"
        />
      </div>
    </div>
  </div>
</template>
