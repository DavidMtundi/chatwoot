<script setup>
import { useChannelList } from 'dashboard/composables/useChannelList';
import ChannelItem from 'dashboard/components/widgets/ChannelItem.vue';

const { channelList, enabledFeatures, openChannelSetup } = useChannelList();
</script>

<template>
  <div
    class="grid max-w-3xl grid-cols-1 xs:grid-cols-2 mx-0 gap-6 sm:grid-cols-3 p-8"
  >
    <ChannelItem
      v-for="channel in channelList"
      :key="channel.key"
      :channel="channel"
      :enabled-features="enabledFeatures"
      @channel-item-click="openChannelSetup"
    />
  </div>
</template>
