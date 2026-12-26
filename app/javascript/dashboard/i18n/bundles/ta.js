const files = import.meta.glob('../locale/ta/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
