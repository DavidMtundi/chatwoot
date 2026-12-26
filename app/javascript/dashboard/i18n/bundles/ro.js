const files = import.meta.glob('../locale/ro/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
