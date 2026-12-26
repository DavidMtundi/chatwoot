const files = import.meta.glob('../locale/id/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
