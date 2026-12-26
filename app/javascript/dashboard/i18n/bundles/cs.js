const files = import.meta.glob('../locale/cs/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
