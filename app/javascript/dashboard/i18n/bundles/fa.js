const files = import.meta.glob('../locale/fa/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
