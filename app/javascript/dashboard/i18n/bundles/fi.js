const files = import.meta.glob('../locale/fi/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
