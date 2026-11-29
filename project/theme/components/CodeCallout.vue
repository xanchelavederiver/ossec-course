<script setup>
import { revealCodeCallout } from './codeCallouts'

const props = defineProps({
  /** `calloutId` of the CodeSnippet to scroll. */
  target: { type: String, required: true },
  /** Number shown in the bubble. */
  n: { type: Number, required: true },
  /** First source row of the corresponding TCallout. */
  line: { type: Number, required: true },
  /** Number of source rows covered by the corresponding TCallout. */
  rows: { type: Number, default: 1 },
})

function reveal() {
  revealCodeCallout(props.target, props.line, props.rows)
}
</script>

<template>
  <button
    type="button"
    class="co-ball code-callout"
    :title="`Scroll to source line ${line}`"
    :aria-label="`Scroll to source line ${line}`"
    @click.stop="reveal"
  >{{ n }}</button>
</template>
