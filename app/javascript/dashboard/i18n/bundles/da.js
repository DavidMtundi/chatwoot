const files = import.meta.glob('../locale/da/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
