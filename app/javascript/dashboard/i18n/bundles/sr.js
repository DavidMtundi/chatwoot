const files = import.meta.glob('../locale/sr/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
