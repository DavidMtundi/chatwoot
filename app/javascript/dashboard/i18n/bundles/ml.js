const files = import.meta.glob('../locale/ml/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
