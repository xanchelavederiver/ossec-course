<script setup>
const name = import.meta.env.VITE_LECTURER_NAME?.trim()
const email = import.meta.env.VITE_LECTURER_EMAIL?.trim()
const date = import.meta.env.VITE_LECTURE_DATE?.trim()
</script>

<template>
  <div v-if="name || email || date" class="lecturer-details">
    <div v-if="name" class="lecturer-name">{{ name }}</div>
    <div v-if="email">
      <a :href="`mailto:${email}`">{{ email }}</a>
    </div>
    <div v-if="date">{{ date }}</div>
  </div>
</template>

<style scoped>
.lecturer-details {
  margin-top: 2rem;
  font-size: 0.9rem;
  line-height: 1.6;
  opacity: 0.75;
}

.lecturer-name {
  font-size: 1.05rem;
  font-weight: 600;
  opacity: 1;
}

a {
  color: inherit;
  text-decoration: none;
}
</style>
